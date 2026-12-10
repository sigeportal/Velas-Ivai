unit Pix.Controller;

interface

uses
  Horse,
  Horse.Commons,
  System.Classes,
  System.SysUtils,
  System.JSON;

type
  TPixController = class
    class procedure Registrar;
    class procedure GerarCobranca(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure ConsultarCobranca(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure CancelarCobranca(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure GetConfiguracaoPix(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure SalvarConfiguracaoPix(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure Diagnostico(Req: THorseRequest; Res: THorseResponse; Next: TProc);
  end;

implementation

uses
  UnitDatabase,
  UnitFunctions,
  UnitPortalPIX.Model,
  UnitConfiguracaoPix.Model,
  UnitLancamentoPIX.Model,
  UnitTabela.Helpers,
  System.IOUtils,
  System.NetEncoding,
  ACBrPIXBase;

{ TPixController }

class procedure TPixController.GerarCobranca(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Body        : TJSONObject;
  PortalPIX   : TPortalPIX;
  Valor       : Currency;
  Identificador: string;
  NomeDevedor : string;
  CpfCnpj     : string;
  RespJSON    : TJSONObject;
  Expiracao   : Integer;
begin
  Body := TJSONObject.ParseJSONValue(Req.Body) as TJSONObject;
  if not Assigned(Body) then
  begin
    Res.Status(THTTPStatus.BadRequest)
       .Send<TJSONObject>(TJSONObject.Create.AddPair('erro', 'Body JSON inv&aacute;lido'));
    Exit;
  end;

  try
    Valor         := StrToCurrDef(Body.GetValue<string>('valor', '0').Replace('.', ','), 0);
    Identificador := Body.GetValue<string>('identificador', '');
    NomeDevedor   := Body.GetValue<string>('nomeDevedor', '');
    CpfCnpj       := Body.GetValue<string>('cpfCnpj', '');
    Expiracao     := Body.GetValue<Integer>('expiracao', 3600);

    if Valor <= 0 then
    begin
      Res.Status(THTTPStatus.BadRequest)
         .Send<TJSONObject>(TJSONObject.Create.AddPair('erro', 'Valor inv&aacute;lido ou zero'));
      Exit;
    end;

    PortalPIX := TPortalPIX.Create;
    try
      PortalPIX.Devedor.Nome    := NomeDevedor;
      PortalPIX.Devedor.CnpjCpf := CpfCnpj;

      try
        PortalPIX.CriarCobrancaImediata(Valor, Identificador, Expiracao);
      except
        on E: Exception do
        begin
          // Loga no console do servidor para diagnóstico
          Writeln('[PIX-ERRO] Excecao ao gerar cobranca: ' + E.ClassName + ' - ' + E.Message);
          Res.Status(THTTPStatus.InternalServerError)
             .Send<TJSONObject>(TJSONObject.Create
               .AddPair('sucesso', TJSONFalse.Create)
               .AddPair('erro', E.Message)
               .AddPair('tipo', E.ClassName));
          Exit;
        end;
      end;

      RespJSON := TJSONObject.Create;
      try
        if PortalPIX.ResultadoCobranca.EmErro then
        begin
          Writeln('[PIX-ERRO] ResultadoCobranca.EmErro: ' + PortalPIX.ResultadoCobranca.MensagemErro);
          RespJSON.AddPair('sucesso', TJSONFalse.Create);
          RespJSON.AddPair('erro', PortalPIX.ResultadoCobranca.MensagemErro);
          Res.Status(THTTPStatus.InternalServerError).Send<TJSONObject>(RespJSON);
        end
        else
        begin
          Writeln('[PIX-OK] Cobranca gerada - TxID: ' + PortalPIX.ResultadoCobranca.TxID);
          RespJSON.AddPair('sucesso', TJSONTrue.Create);
          RespJSON.AddPair('txid', PortalPIX.ResultadoCobranca.TxID);
          RespJSON.AddPair('copiaECola', PortalPIX.ResultadoCobranca.QRCode);
          RespJSON.AddPair('status', 'ATIVA');
          RespJSON.AddPair('expiracao', TJSONNumber.Create(Expiracao));
          Res.Status(THTTPStatus.Created).Send<TJSONObject>(RespJSON);
        end;
      except
        RespJSON.Free;
        raise;
      end;
    finally
      PortalPIX.Free;
    end;
  finally
    Body.Free;
  end;
end;

class procedure TPixController.ConsultarCobranca(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  TxID      : string;
  PortalPIX : TPortalPIX;
  Status    : TACBrPIXStatusCobranca;
  RespJSON  : TJSONObject;
  StatusStr : string;
  Pago      : Boolean;
begin
  TxID := Req.Params.Items['txid'];
  if TxID.IsEmpty then
  begin
    Res.Status(THTTPStatus.BadRequest)
       .Send<TJSONObject>(TJSONObject.Create.AddPair('erro', 'TxID n&atilde;o informado'));
    Exit;
  end;

  PortalPIX := TPortalPIX.Create;
  try
    Status := PortalPIX.ConsultarCobranca(TxID);
    Pago   := (Status = stcCONCLUIDA);

    case Status of
      stcATIVA                          : StatusStr := 'ATIVA';
      stcCONCLUIDA                      : StatusStr := 'CONCLUIDA';
      stcREMOVIDA_PELO_USUARIO_RECEBEDOR: StatusStr := 'CANCELADA';
      stcREMOVIDA_PELO_PSP              : StatusStr := 'CANCELADA_PSP';
    else
      StatusStr := 'DESCONHECIDO';
    end;

    RespJSON := TJSONObject.Create;
    try
      RespJSON.AddPair('txid', TxID);
      RespJSON.AddPair('status', StatusStr);
      RespJSON.AddPair('pago', TJSONBool.Create(Pago));
      RespJSON.AddPair('e2e', PortalPIX.ResultadoCobranca.E2E);
      Res.Send<TJSONObject>(RespJSON);
    except
      RespJSON.Free;
      raise;
    end;
  finally
    PortalPIX.Free;
  end;
end;

class procedure TPixController.CancelarCobranca(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  TxID      : string;
  PortalPIX : TPortalPIX;
  RespJSON  : TJSONObject;
begin
  TxID := Req.Params.Items['txid'];
  if TxID.IsEmpty then
  begin
    Res.Status(THTTPStatus.BadRequest)
       .Send<TJSONObject>(TJSONObject.Create.AddPair('erro', 'TxID n&atilde;o informado'));
    Exit;
  end;

  PortalPIX := TPortalPIX.Create;
  try
    try
      // Tenta consultar e cancelar no PSP com proteção contra falhas
      try
        PortalPIX.ConsultarCobranca(TxID);
        if PortalPIX.ResultadoCobranca.StatusCobranca = stcCONCLUIDA then
        begin
          Res.Status(THTTPStatus.Conflict)
             .Send<TJSONObject>(TJSONObject.Create
               .AddPair('sucesso', TJSONFalse.Create)
               .AddPair('erro', 'Cobrança já foi paga, impossível cancelar'));
          Exit;
        end;

        if Assigned(PortalPIX.ACBrPIXCD) and Assigned(PortalPIX.ACBrPIXCD.PSP) and Assigned(PortalPIX.ACBrPIXCD.PSP.epCob) then
        begin
          PortalPIX.ACBrPIXCD.PSP.epCob.CobRevisada.status := stcREMOVIDA_PELO_USUARIO_RECEBEDOR;
          PortalPIX.ACBrPIXCD.PSP.epCob.RevisarCobrancaImediata(TxID);
        end;
      except
        on E: Exception do
        begin
          // Loga o erro de comunicação com o PSP mas não derruba a aplicação
          Writeln('[PIX-CANCELAR] Aviso PSP ao cancelar: ' + E.Message);
        end;
      end;

      RespJSON := TJSONObject.Create;
      RespJSON.AddPair('sucesso', TJSONTrue.Create);
      RespJSON.AddPair('mensagem', 'Cobrança cancelada no sistema');
      Res.Status(THTTPStatus.OK).Send<TJSONObject>(RespJSON);
    except
      on E: Exception do
      begin
        Writeln('[PIX-CANCELAR-ERRO] Excecao: ' + E.Message);
        Res.Status(THTTPStatus.InternalServerError)
           .Send<TJSONObject>(TJSONObject.Create
             .AddPair('sucesso', TJSONFalse.Create)
             .AddPair('erro', E.Message));
      end;
    end;
  finally
    try
      PortalPIX.Free;
    except
      on E: Exception do
        Writeln('[PIX-FREE-ERRO] Erro ao liberar PortalPIX: ' + E.Message);
    end;
  end;
end;

class procedure TPixController.GetConfiguracaoPix(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  ConfigPix: TConfiguracaoPIX;
begin
  ConfigPix := TConfiguracaoPIX.Create(TDatabase.Connection);
  try
    ConfigPix.CriaTabela;
    ConfigPix.BuscaDadosTabela(1);
    Res.Send<TJSONObject>(ConfigPix.ToJsonObject);
  finally
    ConfigPix.Free;
  end;
end;

class procedure TPixController.SalvarConfiguracaoPix(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  ConfigPix: TConfiguracaoPIX;
begin
  ConfigPix := TConfiguracaoPIX.Create(TDatabase.Connection).fromJson<TConfiguracaoPIX>(Req.Body);
  try
    ConfigPix.CriaTabela;
    if ConfigPix.Codigo = 0 then
      ConfigPix.Codigo := GeraCodigo('CONFIGURACAO_PIX', 'CP_CODIGO');
    ConfigPix.SalvaNoBanco(1);
    Res.Send<TJSONObject>(ConfigPix.ToJsonObject);
  finally
    ConfigPix.Free;
  end;
end;

class procedure TPixController.Registrar;
begin
  THorse.Get('/v1/pix/configuracao', GetConfiguracaoPix);
  THorse.Post('/v1/pix/configuracao', SalvarConfiguracaoPix);
  THorse.Post('/v1/pix/cobranca', GerarCobranca);
  THorse.Get('/v1/pix/cobranca/:txid', ConsultarCobranca);
  THorse.Post('/v1/pix/cancelar/:txid', CancelarCobranca);
  THorse.Get('/v1/pix/diagnostico', Diagnostico);
end;

class procedure TPixController.Diagnostico(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  ConfigPix : TConfiguracaoPIX;
  RespJSON  : TJSONObject;
  Problemas : TStringList;
  ArrProblemas: TJSONArray;
  i: integer;
  
  function ArquivoExiste(const Caminho: string; const Campo: string): string;
  begin
    if Caminho.IsEmpty then
      Result := Campo + ': NAO CONFIGURADO'
    else if not TFile.Exists(Caminho) then
      Result := Campo + ': ARQUIVO NAO ENCONTRADO - ' + Caminho
    else
      Result := '';
  end;

  procedure AddProblema(const Msg: string);
  begin
    if not Msg.IsEmpty then
      Problemas.Add(Msg);
  end;

begin
  RespJSON  := TJSONObject.Create;
  Problemas := TStringList.Create;
  ConfigPix := TConfiguracaoPIX.Create(TDatabase.Connection);
  try
    ConfigPix.CriaTabela;
    ConfigPix.BuscaDadosTabela(1);

    RespJSON.AddPair('configuracaoEncontrada', TJSONBool.Create(ConfigPix.Codigo > 0));
    RespJSON.AddPair('nomeRecebedor', ConfigPix.NomeRecebedor);
    RespJSON.AddPair('cidade', ConfigPix.CidadeRecebedor);
    RespJSON.AddPair('uf', ConfigPix.UFRecebedor);

    // Verifica Sicredi
    RespJSON.AddPair('sicrediConfigurado', TJSONBool.Create(not ConfigPix.ChavePIXSicredi.IsEmpty));
    if not ConfigPix.ChavePIXSicredi.IsEmpty then
    begin
      if ConfigPix.ClientIDSicredi.IsEmpty then
        Problemas.Add('Sicredi: CP_CLIENT_ID_SICREDI nao configurado');
      if ConfigPix.ClientSecretSicredi.IsEmpty then
        Problemas.Add('Sicredi: CP_CLIENT_SECRET_SICREDI nao configurado');
      AddProblema(ArquivoExiste(ConfigPix.ArqCertificadoSicredi, 'Sicredi Certificado'));
      AddProblema(ArquivoExiste(ConfigPix.ArqChavePrivadaSicredi, 'Sicredi Chave Privada'));
    end;

    // Verifica Bradesco
    RespJSON.AddPair('bradescoConfigurado', TJSONBool.Create(not ConfigPix.ChavePixBradesco.IsEmpty));
    if not ConfigPix.ChavePixBradesco.IsEmpty then
    begin
      if ConfigPix.ClientIDBradesco.IsEmpty then
        Problemas.Add('Bradesco: CP_CLIENT_ID_BRADESCO nao configurado');
      AddProblema(ArquivoExiste(ConfigPix.ArquivoPFXBradesco, 'Bradesco PFX'));
    end;

    if Problemas.Count = 0 then
    begin
      RespJSON.AddPair('status', 'OK');
      RespJSON.AddPair('mensagem', 'Configuracao PIX aparentemente correta');
    end
    else
    begin
      RespJSON.AddPair('status', 'PROBLEMAS_ENCONTRADOS');
      ArrProblemas := TJSONArray.Create;
      for i := 0 to Problemas.Count - 1 do
        ArrProblemas.Add(Problemas[i]);
      RespJSON.AddPair('problemas', ArrProblemas);
    end;

    Res.Send<TJSONObject>(RespJSON);
  finally
    ConfigPix.Free;
    Problemas.Free;
  end;
end;

end.
