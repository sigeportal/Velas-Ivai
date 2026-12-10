unit RecepcaoTransferencias.Controller;

interface

uses
  Horse,
  Horse.Commons,
  Horse.GBSwagger,
  Classes,
  SysUtils,
  System.Json,
  DB,
  UnitConnection.Model.Interfaces,
  DataSet.Serialize;

type
  TRecepcaoTransferenciasController = class
  public
    class procedure Registrar;
    class procedure PostRecepcionar(Req: THorseRequest; Res: THorseResponse; Next: TProc); static;
  end;

implementation

uses
  UnitDatabase,
  UnitFunctions,
  UnitProdutos.Model;

class procedure TRecepcaoTransferenciasController.Registrar;
begin
  THorse.Post('/v1/transferencias/recepcionar', PostRecepcionar);
  THorse.Post('/transferencias/recepcionar', PostRecepcionar);
  THorse.Post('/v1/transferencia/recepcionar', PostRecepcionar);
  THorse.Post('/transferencia/recepcionar', PostRecepcionar);
  THorse.Post('/v1/recepcao-transferencia', PostRecepcionar);
  THorse.Post('/recepcao-transferencia', PostRecepcionar);
end;

class procedure TRecepcaoTransferenciasController.PostRecepcionar(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  JsonVal: TJSONValue;
  BodyObj, ResObj, ItemObj: TJSONObject;
  ItensArr: TJSONArray;
  i: Integer;
  TransferenciaId, FilialOrigem, FilialDestino: Integer;
  UsuarioRecebimento, StatusFinal, ObsGeral: string;
  Cadastrados, Incrementados, TotalItens: Integer;

  // Variáveis de cada item
  ProCodigo, CodigoGrade, GrupoId, CodHis: Integer;
  ProNome, ProCodBarra, ProNcm, ProCfop, ProCest, ProEmbalagem, ProBalanca, ProTamanho, DescricaoOrigem: string;
  QtdEnviada, QtdConferida, ValorUnitario, CustoUnitario, QtdEstoqueFinal: Double;
  JustificativaItem: string;

  QueryCheck, QueryExec, QueryHist: iQuery;
  DataHoje: string;
  TipoFiscal: string;
  IsFiscal: Boolean;
begin
  JsonVal := nil;
  ResObj := TJSONObject.Create;
  Cadastrados := 0;
  Incrementados := 0;
  TotalItens := 0;

  try
    if Req.Body = '' then
    begin
      ResObj.AddPair('sucesso', TJSONBool.Create(False));
      ResObj.AddPair('mensagem', 'Payload JSON vazio');
      Res.Send<TJSONObject>(ResObj).Status(THTTPStatus.BadRequest);
      Exit;
    end;

    JsonVal := TJSONObject.ParseJSONValue(Req.Body);
    if (JsonVal = nil) or not (JsonVal is TJSONObject) then
    begin
      ResObj.AddPair('sucesso', TJSONBool.Create(False));
      ResObj.AddPair('mensagem', 'Formato JSON invalido');
      Res.Send<TJSONObject>(ResObj).Status(THTTPStatus.BadRequest);
      Exit;
    end;

    BodyObj := TJSONObject(JsonVal);

    TransferenciaId := 0;
    if BodyObj.GetValue('transferenciaId') <> nil then
      TransferenciaId := StrToIntDef(BodyObj.GetValue('transferenciaId').Value, 0)
    else if BodyObj.GetValue('tr_id') <> nil then
      TransferenciaId := StrToIntDef(BodyObj.GetValue('tr_id').Value, 0);

    FilialOrigem := 1;
    if BodyObj.GetValue('origem') <> nil then
      FilialOrigem := StrToIntDef(BodyObj.GetValue('origem').Value, 1)
    else if BodyObj.GetValue('tr_origem') <> nil then
      FilialOrigem := StrToIntDef(BodyObj.GetValue('tr_origem').Value, 1);

    FilialDestino := 1;
    if BodyObj.GetValue('destino') <> nil then
      FilialDestino := StrToIntDef(BodyObj.GetValue('destino').Value, 1)
    else if BodyObj.GetValue('tr_destino') <> nil then
      FilialDestino := StrToIntDef(BodyObj.GetValue('tr_destino').Value, 1);

    UsuarioRecebimento := 'OPERADOR';
    if BodyObj.GetValue('usuarioRecebimento') <> nil then
      UsuarioRecebimento := BodyObj.GetValue('usuarioRecebimento').Value
    else if BodyObj.GetValue('tr_usuario_recebimento') <> nil then
      UsuarioRecebimento := BodyObj.GetValue('tr_usuario_recebimento').Value;

    StatusFinal := 'RECEBIDO';
    if BodyObj.GetValue('status') <> nil then
      StatusFinal := BodyObj.GetValue('status').Value;

    ObsGeral := '';
    if BodyObj.GetValue('obs') <> nil then
      ObsGeral := BodyObj.GetValue('obs').Value;

    TipoFiscal := 'Não Fiscal';
    if BodyObj.GetValue('tipoFiscal') <> nil then
      TipoFiscal := BodyObj.GetValue('tipoFiscal').Value
    else if BodyObj.GetValue('tr_tipo_fiscal') <> nil then
      TipoFiscal := BodyObj.GetValue('tr_tipo_fiscal').Value;

    // Identifica se a recepção deve ser gravada no Banco Fiscal ou Operacional
    IsFiscal := (Pos('FISCAL', UpperCase(TipoFiscal)) > 0) and 
                (Pos('NÃO', UpperCase(TipoFiscal)) = 0) and 
                (Pos('NAO', UpperCase(TipoFiscal)) = 0);

    ItensArr := nil;
    if BodyObj.GetValue('itens') <> nil then
      ItensArr := BodyObj.GetValue('itens') as TJSONArray;

    if (ItensArr = nil) or (ItensArr.Count = 0) then
    begin
      ResObj.AddPair('sucesso', TJSONBool.Create(False));
      ResObj.AddPair('mensagem', 'Nenhum item informado para recepcao');
      Res.Send<TJSONObject>(ResObj).Status(THTTPStatus.BadRequest);
      Exit;
    end;

    DataHoje := FormatDateTime('yyyy-mm-dd', Now);

    // IDEMPOTÊNCIA: Evita receber a mesma transferência duas vezes e duplicar o estoque
    if TransferenciaId > 0 then
    begin
      if IsFiscal then
        QueryCheck := TDatabase.QueryFiscal
      else
        QueryCheck := TDatabase.Query;

      QueryCheck.Clear;
      QueryCheck.Add('SELECT COUNT(*) AS TOTAL FROM HIS_PRO WHERE HP_TIPO2 = 7 AND HP_DOC = :DOC');
      QueryCheck.AddParam('DOC', IntToStr(TransferenciaId));
      QueryCheck.Open;
      if QueryCheck.DataSet.FieldByName('TOTAL').AsInteger > 0 then
      begin
        ResObj.AddPair('sucesso', TJSONBool.Create(False));
        ResObj.AddPair('mensagem', 'Transferencia #' + IntToStr(TransferenciaId) + ' ja foi recepcionada anteriormente no PDV! O estoque foi preservado sem duplicacoes.');
        ResObj.AddPair('transferenciaId', TJSONNumber.Create(TransferenciaId));
        ResObj.AddPair('jaRecebida', TJSONBool.Create(True));
        ResObj.AddPair('statusFinal', 'RECEBIDO');
        Res.Send<TJSONObject>(ResObj).Status(THTTPStatus.OK);
        Exit;
      end;
    end;

    // Itera sobre todos os itens da transferência
    for i := 0 to Pred(ItensArr.Count) do
    begin
      if not (ItensArr.Items[i] is TJSONObject) then
        Continue;

      ItemObj := TJSONObject(ItensArr.Items[i]);
      Inc(TotalItens);

      ProCodigo := 0;
      if ItemObj.GetValue('produtoId') <> nil then
        ProCodigo := StrToIntDef(ItemObj.GetValue('produtoId').Value, 0)
      else if ItemObj.GetValue('codigo') <> nil then
        ProCodigo := StrToIntDef(ItemObj.GetValue('codigo').Value, 0)
      else if ItemObj.GetValue('tri_produto_id') <> nil then
        ProCodigo := StrToIntDef(ItemObj.GetValue('tri_produto_id').Value, 0)
      else if ItemObj.GetValue('PRO_CODIGO') <> nil then
        ProCodigo := StrToIntDef(ItemObj.GetValue('PRO_CODIGO').Value, 0)
      else if ItemObj.GetValue('produto_id') <> nil then
        ProCodigo := StrToIntDef(ItemObj.GetValue('produto_id').Value, 0);

      ProNome := '';
      if ItemObj.GetValue('nome') <> nil then
        ProNome := ItemObj.GetValue('nome').Value
      else if ItemObj.GetValue('descricao') <> nil then
        ProNome := ItemObj.GetValue('descricao').Value;

      ProCodBarra := '';
      if ItemObj.GetValue('codbarra') <> nil then
        ProCodBarra := ItemObj.GetValue('codbarra').Value
      else if ItemObj.GetValue('ean') <> nil then
        ProCodBarra := ItemObj.GetValue('ean').Value;

      ProNcm := '';
      if ItemObj.GetValue('ncm') <> nil then
        ProNcm := ItemObj.GetValue('ncm').Value;

      ProCfop := '5102';
      if ItemObj.GetValue('cfop') <> nil then
        ProCfop := ItemObj.GetValue('cfop').Value;

      ProCest := '';
      if ItemObj.GetValue('cest') <> nil then
        ProCest := ItemObj.GetValue('cest').Value;

      ProEmbalagem := 'UN';
      if ItemObj.GetValue('embalagem') <> nil then
        ProEmbalagem := ItemObj.GetValue('embalagem').Value;

      ProBalanca := 'N';
      if ItemObj.GetValue('balanca') <> nil then
        ProBalanca := ItemObj.GetValue('balanca').Value;

      GrupoId := 1;
      if ItemObj.GetValue('grupo') <> nil then
        GrupoId := StrToIntDef(ItemObj.GetValue('grupo').Value, 1)
      else if ItemObj.GetValue('categoria') <> nil then
        GrupoId := StrToIntDef(ItemObj.GetValue('categoria').Value, 1);

      QtdEnviada := 0.0;
      if ItemObj.GetValue('quantidade') <> nil then
        QtdEnviada := StrToFloatDef(ItemObj.GetValue('quantidade').Value.Replace('.', ','), 0.0)
      else if ItemObj.GetValue('tri_quantidade') <> nil then
        QtdEnviada := StrToFloatDef(ItemObj.GetValue('tri_quantidade').Value.Replace('.', ','), 0.0);

      QtdConferida := QtdEnviada;
      if ItemObj.GetValue('quantidadeConferida') <> nil then
        QtdConferida := StrToFloatDef(ItemObj.GetValue('quantidadeConferida').Value.Replace('.', ','), QtdEnviada)
      else if ItemObj.GetValue('tri_qtd_conferida') <> nil then
        QtdConferida := StrToFloatDef(ItemObj.GetValue('tri_qtd_conferida').Value.Replace('.', ','), QtdEnviada);

      ValorUnitario := 0.0;
      if ItemObj.GetValue('valor') <> nil then
        ValorUnitario := StrToFloatDef(ItemObj.GetValue('valor').Value.Replace('.', ','), 0.0)
      else if ItemObj.GetValue('tri_valor') <> nil then
        ValorUnitario := StrToFloatDef(ItemObj.GetValue('tri_valor').Value.Replace('.', ','), 0.0);

      CustoUnitario := 0.0;
      if ItemObj.GetValue('custo') <> nil then
        CustoUnitario := StrToFloatDef(ItemObj.GetValue('custo').Value.Replace('.', ','), 0.0);

      JustificativaItem := '';
      if ItemObj.GetValue('justificativa') <> nil then
        JustificativaItem := ItemObj.GetValue('justificativa').Value
      else if ItemObj.GetValue('tri_justificativa') <> nil then
        JustificativaItem := ItemObj.GetValue('tri_justificativa').Value;

      if ProCodigo <= 0 then
        Continue;

      // 1. VERIFICA SE O PRODUTO JÁ EXISTE NO BANCO (FISCAL OU OPERACIONAL)
      if IsFiscal then
        QueryCheck := TDatabase.QueryFiscal
      else
        QueryCheck := TDatabase.Query;

      QueryCheck.Clear;
      QueryCheck.Add('SELECT PRO_CODIGO, PRO_QUANTIDADE FROM PRODUTOS WHERE PRO_CODIGO = :CODIGO');
      QueryCheck.AddParam('CODIGO', ProCodigo);
      QueryCheck.Open;

      if QueryCheck.DataSet.IsEmpty then
      begin
        // PRODUTO NOVO -> INSERE CADASTRO COMPLETO COM O MESMO CÓDIGO DO CD
        if IsFiscal then
          QueryExec := TDatabase.QueryFiscal
        else
          QueryExec := TDatabase.Query;

        QueryExec.Clear;
        QueryExec.Add('INSERT INTO PRODUTOS (');
        QueryExec.Add('  PRO_CODIGO, PRO_NOME, PRO_DESCRICAO, PRO_CODBARRA, PRO_VALORV, PRO_VALORC, ');
        QueryExec.Add('  PRO_QUANTIDADE, PRO_EMBALAGEM, PRO_GRU, PRO_NCM, PRO_CFOP, PRO_CEST, ');
        QueryExec.Add('  PRO_BALANCA, PRO_ESTADO, PRO_DATAUC, PRO_DATAUA, PRO_ESTOQUE');
        QueryExec.Add(') VALUES (');
        QueryExec.Add('  :PRO_CODIGO, :PRO_NOME, :PRO_DESCRICAO, :PRO_CODBARRA, :PRO_VALORV, :PRO_VALORC, ');
        QueryExec.Add('  :PRO_QUANTIDADE, :PRO_EMBALAGEM, :PRO_GRU, :PRO_NCM, :PRO_CFOP, :PRO_CEST, ');
        QueryExec.Add('  :PRO_BALANCA, ''ATIVO'', CURRENT_DATE, CURRENT_DATE, ''S''');
        QueryExec.Add(')');

        QueryExec.AddParam('PRO_CODIGO', ProCodigo);
        if ProNome <> '' then
          QueryExec.AddParam('PRO_NOME', Copy(ProNome, 1, 50))
        else
          QueryExec.AddParam('PRO_NOME', 'PRODUTO #' + IntToStr(ProCodigo));
        QueryExec.AddParam('PRO_DESCRICAO', Copy(ProNome, 1, 30));
        QueryExec.AddParam('PRO_CODBARRA', Copy(ProCodBarra, 1, 30));
        QueryExec.AddParam('PRO_VALORV', ValorUnitario);
        QueryExec.AddParam('PRO_VALORC', CustoUnitario);
        QueryExec.AddParam('PRO_QUANTIDADE', QtdConferida);
        QueryExec.AddParam('PRO_EMBALAGEM', Copy(ProEmbalagem, 1, 10));
        QueryExec.AddParam('PRO_GRU', GrupoId);
        QueryExec.AddParam('PRO_NCM', Copy(ProNcm, 1, 10));
        QueryExec.AddParam('PRO_CFOP', Copy(ProCfop, 1, 5));
        QueryExec.AddParam('PRO_CEST', Copy(ProCest, 1, 10));
        QueryExec.AddParam('PRO_BALANCA', Copy(ProBalanca, 1, 1));

        QueryExec.ExecSQL;
        Inc(Cadastrados);
      end
      else
      begin
        // PRODUTO EXISTENTE -> ATUALIZA CADASTRO E INCREMENTA ESTOQUE
        if IsFiscal then
          QueryExec := TDatabase.QueryFiscal
        else
          QueryExec := TDatabase.Query;

        QueryExec.Clear;
        QueryExec.Add('UPDATE PRODUTOS SET ');
        QueryExec.Add('  PRO_QUANTIDADE = PRO_QUANTIDADE + :QTD_RECEBIDA, ');
        QueryExec.Add('  PRO_DATAUA = CURRENT_DATE, ');
        if ProNome <> '' then
          QueryExec.Add('  PRO_NOME = :PRO_NOME, PRO_DESCRICAO = :PRO_DESCRICAO, ');
        if ProCodBarra <> '' then
          QueryExec.Add('  PRO_CODBARRA = :PRO_CODBARRA, ');
        if ValorUnitario > 0 then
          QueryExec.Add('  PRO_VALORV = :PRO_VALORV, ');
        if CustoUnitario > 0 then
          QueryExec.Add('  PRO_VALORC = :PRO_VALORC, ');
        if ProNcm <> '' then
          QueryExec.Add('  PRO_NCM = :PRO_NCM, ');
        if ProCfop <> '' then
          QueryExec.Add('  PRO_CFOP = :PRO_CFOP, ');
        QueryExec.Add('  PRO_ESTADO = ''ATIVO'' ');
        QueryExec.Add('WHERE PRO_CODIGO = :PRO_CODIGO');

        QueryExec.AddParam('QTD_RECEBIDA', QtdConferida);
        if ProNome <> '' then
        begin
          QueryExec.AddParam('PRO_NOME', Copy(ProNome, 1, 50));
          QueryExec.AddParam('PRO_DESCRICAO', Copy(ProNome, 1, 30));
        end;
        if ProCodBarra <> '' then
          QueryExec.AddParam('PRO_CODBARRA', Copy(ProCodBarra, 1, 30));
        if ValorUnitario > 0 then
          QueryExec.AddParam('PRO_VALORV', ValorUnitario);
        if CustoUnitario > 0 then
          QueryExec.AddParam('PRO_VALORC', CustoUnitario);
        if ProNcm <> '' then
          QueryExec.AddParam('PRO_NCM', Copy(ProNcm, 1, 10));
        if ProCfop <> '' then
          QueryExec.AddParam('PRO_CFOP', Copy(ProCfop, 1, 5));
        QueryExec.AddParam('PRO_CODIGO', ProCodigo);

        QueryExec.ExecSQL;
        Inc(Incrementados);
      end;

        // 2. REGISTRA MOVIMENTAÇÃO DE ESTOQUE LOCAL (HIS_PRO / HISTÓRICO)
        try
          // Busca o estoque final atualizado do produto
          QueryCheck.Clear;
          QueryCheck.Add('SELECT PRO_QUANTIDADE FROM PRODUTOS WHERE PRO_CODIGO = :CODIGO');
          QueryCheck.AddParam('CODIGO', ProCodigo);
          QueryCheck.Open;

          QtdEstoqueFinal := 0.0;
          if not QueryCheck.DataSet.IsEmpty then
            QtdEstoqueFinal := QueryCheck.DataSet.FieldByName('PRO_QUANTIDADE').AsFloat;

          // Formata a descrição da origem
          if (FilialOrigem = 1) or (FilialOrigem = 5) then
            DescricaoOrigem := 'TR - CD > UNIDADE ' + IntToStr(FilialDestino)
          else
            DescricaoOrigem := 'TR - UND ' + IntToStr(FilialOrigem) + ' > UND ' + IntToStr(FilialDestino);

          CodHis := IncrementaGenerator('GEN_HP');
          if CodHis <= 0 then
            CodHis := GeraCodigo('HIS_PRO', 'HP_CODIGO');

          if IsFiscal then
            QueryHist := TDatabase.QueryFiscal
          else
            QueryHist := TDatabase.Query;

          QueryHist.Clear;
          QueryHist.Add('INSERT INTO HIS_PRO (');
          QueryHist.Add('  HP_CODIGO, HP_DATA, HP_PRO, HP_ORIGEM, HP_DOC, HP_QUANTIDADE,');
          QueryHist.Add('  HP_VALORC, HP_VALORV, HP_VALORCM, HP_VALOROP, HP_VALORM, HP_TIPO, HP_TIPO2, HP_QUANTIDADEA');
          QueryHist.Add(') VALUES (');
          QueryHist.Add('  :CODIGO, CURRENT_DATE, :PRO, :ORIGEM, :DOC, :QTD,');
          QueryHist.Add('  :VALORC, :VALORV, :VALORCM, :VALOROP, :VALORM, :TIPO, :TIPO2, :QTD_A');
          QueryHist.Add(')');

          QueryHist.AddParam('CODIGO', CodHis);
          QueryHist.AddParam('PRO', ProCodigo);
          QueryHist.AddParam('ORIGEM', Copy(DescricaoOrigem, 1, 50));
          QueryHist.AddParam('DOC', IntToStr(TransferenciaId));
          QueryHist.AddParam('QTD', QtdConferida);
          QueryHist.AddParam('VALORC', CustoUnitario);
          QueryHist.AddParam('VALORV', ValorUnitario);
          QueryHist.AddParam('VALORCM', ValorUnitario);
          QueryHist.AddParam('VALOROP', 0);
          QueryHist.AddParam('VALORM', 0);
          QueryHist.AddParam('TIPO', 'E');
          QueryHist.AddParam('TIPO2', 7);
          QueryHist.AddParam('QTD_A', QtdEstoqueFinal);
          QueryHist.ExecSQL;
        except
          on E: Exception do
            Writeln('-> Erro ao gravar HIS_PRO na recepcao: ' + E.Message);
        end;
    end;

    ResObj.AddPair('sucesso', TJSONBool.Create(True));
    ResObj.AddPair('mensagem', 'Transferencia recepcionada com sucesso no PDV');
    ResObj.AddPair('transferenciaId', TJSONNumber.Create(TransferenciaId));
    ResObj.AddPair('totalItens', TJSONNumber.Create(TotalItens));
    ResObj.AddPair('cadastrados', TJSONNumber.Create(Cadastrados));
    ResObj.AddPair('incrementados', TJSONNumber.Create(Incrementados));
    ResObj.AddPair('statusFinal', StatusFinal);

    Res.Send<TJSONObject>(ResObj).Status(THTTPStatus.OK);
  except
    on E: Exception do
    begin
      ResObj := TJSONObject.Create;
      ResObj.AddPair('sucesso', TJSONBool.Create(False));
      ResObj.AddPair('mensagem', 'Erro ao processar recepcao: ' + E.Message);
      Res.Send<TJSONObject>(ResObj).Status(THTTPStatus.InternalServerError);
    end;
  end;
end;

end.
