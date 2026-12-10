unit Relatorios.Controller;

interface

uses
  Horse,
  Horse.Commons,
  Horse.GBSwagger,
  System.SysUtils,
  System.JSON,
  System.DateUtils,
  UnitConnection.Model.Interfaces, UnitTamanho.Model, UnitVeAdicionais.Model,
  UnitAdicionais.Model;

type
  TRelatoriosController = class
  private
    class function SuccessResponse(AData: TJSONValue; const AMessage: string = ''): TJSONObject; static;
    class function ErrorResponse(const AMessage, ACode: string; const ADetails: string = ''): TJSONObject; static;
    class function ParseDateParam(const AValue: string; out ADate: TDate): Boolean; static;
  public
    class procedure Registrar;
    class procedure Resumo(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure VendasAnalitico(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure NFCeEmitidas(Req: THorseRequest; Res: THorseResponse; Next: TProc);

    // 9 Relatórios de Vendas (Confecções / PDV Novo)
    class procedure VendasDiario(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure VendasPorGrupo(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure VendasPorGrupoEspecifico(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure VendasPorProduto(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure VendasPorCliente(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure VendasPorVendedor(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure ComissaoVendedor(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure MediaTickets(Req: THorseRequest; Res: THorseResponse; Next: TProc);
  end;

implementation

uses
  UnitDatabase;

class function TRelatoriosController.SuccessResponse(AData: TJSONValue; const AMessage: string): TJSONObject;
var
  Meta: TJSONObject;
begin
  Result := TJSONObject.Create;
  Meta := TJSONObject.Create;
  Meta.AddPair('timestamp', FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now));

  Result.AddPair('success', TJSONBool.Create(True));
  Result.AddPair('message', AMessage);
  if Assigned(AData) then
    Result.AddPair('data', AData)
  else
    Result.AddPair('data', TJSONNull.Create);
  Result.AddPair('meta', Meta);
end;

class function TRelatoriosController.ErrorResponse(const AMessage, ACode, ADetails: string): TJSONObject;
var
  ErrorObj: TJSONObject;
begin
  Result := TJSONObject.Create;
  ErrorObj := TJSONObject.Create;

  ErrorObj.AddPair('code', ACode);
  if not ADetails.IsEmpty then
    ErrorObj.AddPair('details', ADetails)
  else
    ErrorObj.AddPair('details', TJSONNull.Create);
  ErrorObj.AddPair('fields', TJSONArray.Create);

  Result.AddPair('success', TJSONBool.Create(False));
  Result.AddPair('message', AMessage);
  Result.AddPair('error', ErrorObj);
end;

class function TRelatoriosController.ParseDateParam(const AValue: string; out ADate: TDate): Boolean;
var
  DateTimeValue: TDateTime;
  FS: TFormatSettings;
begin
  FS := TFormatSettings.Create;
  FS.DateSeparator := '-';
  FS.ShortDateFormat := 'yyyy-mm-dd';

  if TryStrToDate(AValue, DateTimeValue, FS) then
  begin
    ADate := DateOf(DateTimeValue);
    Exit(True);
  end;

  FS.DateSeparator := '/';
  FS.ShortDateFormat := 'dd/mm/yyyy';

  Result := TryStrToDate(AValue, DateTimeValue, FS);
  if Result then
    ADate := DateOf(DateTimeValue);
end;

// 2. RELATÓRIO DE VENDAS ANALÍTICO
class procedure TRelatoriosController.VendasAnalitico(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query, Aux: iQuery;
  DataInicio, DataFim: TDate;
  Cliente, Grupo, Vendedor: Integer;
  DataObj, PeriodoObj, TotaisObj, VendaObj, ItemObj, ResumoObj: TJSONObject;
  VendasArr, ItensArr, ResumoArr: TJSONArray;
  VendaAtual, VendaCodigo: Integer;
  TotalGeral, TotalLucro, TotalVista, TotalPrazo: Currency;
begin
  DataInicio := Date - 7;
  DataFim := Date;
  Cliente := 0;
  Grupo := 0;
  Vendedor := 0;

  if Req.Query.ContainsKey('dataInicio') and
     (not ParseDateParam(Req.Query.Items['dataInicio'], DataInicio)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro dataInicio invalido. Use yyyy-mm-dd.', 'VALIDATION_ERROR'));
    Exit;
  end;

  if Req.Query.ContainsKey('dataFim') and
     (not ParseDateParam(Req.Query.Items['dataFim'], DataFim)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro dataFim invalido. Use yyyy-mm-dd.', 'VALIDATION_ERROR'));
    Exit;
  end;

  if DataFim < DataInicio then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('dataFim nao pode ser menor que dataInicio.', 'VALIDATION_ERROR'));
    Exit;
  end;

  if Req.Query.ContainsKey('cliente') and
     (not TryStrToInt(Req.Query.Items['cliente'], Cliente)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro cliente invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  if Req.Query.ContainsKey('grupo') and
     (not TryStrToInt(Req.Query.Items['grupo'], Grupo)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro grupo invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  if Req.Query.ContainsKey('vendedor') and
     (not TryStrToInt(Req.Query.Items['vendedor'], Vendedor)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro vendedor invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  Query := TDatabase.Query;
  Aux := TDatabase.Query;
  DataObj := TJSONObject.Create;
  PeriodoObj := TJSONObject.Create;
  TotaisObj := TJSONObject.Create;
  VendasArr := TJSONArray.Create;

  try
    Query.Clear;
    Query.Add('SELECT');
    Query.Add('  V.VEN_CODIGO, V.VEN_DATA, V.VEN_HORA, V.VEN_VALOR, V.VEN_DIFERENCA,');
    Query.Add('  C.CLI_CODIGO, C.CLI_NOME, F.FUN_CODIGO, F.FUN_NOME AS VENDEDOR_NOME,');
    Query.Add('  VE.VE_CODIGO, VE.VE_PRO, P.PRO_NOME, P.PRO_DESCRICAO, P.PRO_ABC,');
    Query.Add('  VE.VE_QUANTIDADE, VE.VE_VALOR, VE.VE_LUCRO, VE.VE_DESCONTO AS VE_ITEM_DESCONTO,');
    Query.Add('  VE.VE_GRA, T.TAM_SIGLA,');
    Query.Add('  FAT.FAT_TIPOPGM');
    Query.Add('FROM VENDAS V');
    Query.Add('JOIN VEN_EST VE ON VE.VE_VEN = V.VEN_CODIGO');
    Query.Add('JOIN PRODUTOS P ON P.PRO_CODIGO = VE.VE_PRO');
    Query.Add('LEFT JOIN CLIENTES C ON C.CLI_CODIGO = V.VEN_CLI');
    Query.Add('LEFT JOIN FUNCIONARIOS F ON F.FUN_CODIGO = V.VEN_FUN');
    Query.Add('LEFT JOIN FATURAMENTOS FAT ON FAT.FAT_CODIGO = V.VEN_FAT');
    Query.Add('LEFT JOIN GRADES G ON G.GRA_CODIGO = VE.VE_GRA');
    Query.Add('LEFT JOIN TAMANHOS T ON T.TAM_CODIGO = G.GRA_TAM');
    Query.Add('WHERE (V.VEN_DATAC = ''01/01/1900'' OR V.VEN_DATAC IS NULL)');
    Query.Add('  AND V.VEN_DATA BETWEEN :DATA_INI AND :DATA_FIM');
    if Cliente > 0 then
    begin
      Query.Add('  AND V.VEN_CLI = :CLIENTE');
      Query.AddParam('CLIENTE', Cliente);
    end;
    if Grupo > 0 then
    begin
      Query.Add('  AND P.PRO_GRU = :GRUPO');
      Query.AddParam('GRUPO', Grupo);
    end;
    if Vendedor > 0 then
    begin
      Query.Add('  AND V.VEN_FUN = :VENDEDOR');
      Query.AddParam('VENDEDOR', Vendedor);
    end;
    Query.Add('ORDER BY V.VEN_DATA DESC, V.VEN_CODIGO DESC, VE.VE_CODIGO');

    Query.AddParam('DATA_INI', FormatDateTime('dd.mm.yyyy', DataInicio));
    Query.AddParam('DATA_FIM', FormatDateTime('dd.mm.yyyy', DataFim));
    Query.Open;

    VendaAtual := 0;
    VendaObj := nil;
    ItensArr := nil;
    TotalGeral := 0;
    TotalLucro := 0;
    TotalVista := 0;
    TotalPrazo := 0;

    Query.DataSet.First;
    while not Query.DataSet.Eof do
    begin
      VendaCodigo := Query.DataSet.FieldByName('VEN_CODIGO').AsInteger;
      if VendaCodigo <> VendaAtual then
      begin
        if Assigned(VendaObj) then
        begin
          VendaObj.AddPair('itens', ItensArr);
          VendasArr.AddElement(VendaObj);
        end;

        VendaAtual := VendaCodigo;
        VendaObj := TJSONObject.Create;
        ItensArr := TJSONArray.Create;

        VendaObj.AddPair('codigo', TJSONNumber.Create(VendaCodigo));
        VendaObj.AddPair('data', FormatDateTime('yyyy-mm-dd', Query.DataSet.FieldByName('VEN_DATA').AsDateTime));
        VendaObj.AddPair('hora', Query.DataSet.FieldByName('VEN_HORA').AsString);
        VendaObj.AddPair('total', TJSONNumber.Create(Query.DataSet.FieldByName('VEN_VALOR').AsCurrency));
        VendaObj.AddPair('desconto', TJSONNumber.Create(Query.DataSet.FieldByName('VEN_DIFERENCA').AsCurrency));
        VendaObj.AddPair('vendedor', Query.DataSet.FieldByName('VENDEDOR_NOME').AsString);
        VendaObj.AddPair('tipo_pgm', TJSONNumber.Create(Query.DataSet.FieldByName('FAT_TIPOPGM').AsInteger));

        if not Query.DataSet.FieldByName('CLI_CODIGO').IsNull then
        begin
          VendaObj.AddPair('cliente_codigo', TJSONNumber.Create(Query.DataSet.FieldByName('CLI_CODIGO').AsInteger));
          VendaObj.AddPair('cliente_nome', Query.DataSet.FieldByName('CLI_NOME').AsString);
        end
        else
        begin
          VendaObj.AddPair('cliente_codigo', TJSONNull.Create);
          VendaObj.AddPair('cliente_nome', 'CONSUMIDOR');
        end;

        TotalGeral := TotalGeral + Query.DataSet.FieldByName('VEN_VALOR').AsCurrency;
        if Query.DataSet.FieldByName('FAT_TIPOPGM').AsInteger = 1 then
          TotalVista := TotalVista + Query.DataSet.FieldByName('VEN_VALOR').AsCurrency
        else
          TotalPrazo := TotalPrazo + Query.DataSet.FieldByName('VEN_VALOR').AsCurrency;
      end;

      ItemObj := TJSONObject.Create;
      ItemObj.AddPair('codigo', TJSONNumber.Create(Query.DataSet.FieldByName('VE_PRO').AsInteger));
      ItemObj.AddPair('descricao', Query.DataSet.FieldByName('PRO_NOME').AsString);
      ItemObj.AddPair('referencia', Query.DataSet.FieldByName('PRO_ABC').AsString);
      ItemObj.AddPair('tamanho', Query.DataSet.FieldByName('TAM_SIGLA').AsString);
      ItemObj.AddPair('quantidade', TJSONNumber.Create(Query.DataSet.FieldByName('VE_QUANTIDADE').AsFloat));
      ItemObj.AddPair('valor_unitario', TJSONNumber.Create(Query.DataSet.FieldByName('VE_VALOR').AsCurrency));
      ItemObj.AddPair('total', TJSONNumber.Create(Query.DataSet.FieldByName('VE_QUANTIDADE').AsFloat * Query.DataSet.FieldByName('VE_VALOR').AsCurrency));
      ItemObj.AddPair('lucro', TJSONNumber.Create(Query.DataSet.FieldByName('VE_LUCRO').AsCurrency));

      TotalLucro := TotalLucro + Query.DataSet.FieldByName('VE_LUCRO').AsCurrency;
      ItensArr.AddElement(ItemObj);

      Query.DataSet.Next;
    end;

    if Assigned(VendaObj) then
    begin
      VendaObj.AddPair('itens', ItensArr);
      VendasArr.AddElement(VendaObj);
    end;

    // Resumo de Formas de Pagamento no período (com proteção try/except)
    ResumoArr := TJSONArray.Create;
    try
      Aux.Clear;
      Aux.Add('SELECT REC_TIPO, SUM(REC_VALOR) AS VLR_TOTAL');
      Aux.Add('FROM VENDAS');
      Aux.Add('JOIN FATURAMENTOS ON VEN_FAT = FAT_CODIGO');
      Aux.Add('JOIN RECEBIMENTOS ON REC_FAT = FAT_CODIGO');
      Aux.Add('WHERE (VEN_DATAC = ''01/01/1900'' OR VEN_DATAC IS NULL)');
      Aux.Add('  AND VEN_DATA BETWEEN :DATA_INI AND :DATA_FIM');
      Aux.Add('GROUP BY REC_TIPO');
      Aux.AddParam('DATA_INI', FormatDateTime('dd.mm.yyyy', DataInicio));
      Aux.AddParam('DATA_FIM', FormatDateTime('dd.mm.yyyy', DataFim));
      Aux.Open;

      Aux.DataSet.First;
      while not Aux.DataSet.Eof do
      begin
        ResumoObj := TJSONObject.Create;
        ResumoObj.AddPair('tipo', Aux.DataSet.FieldByName('REC_TIPO').AsString);
        ResumoObj.AddPair('valor', TJSONNumber.Create(Aux.DataSet.FieldByName('VLR_TOTAL').AsCurrency));
        ResumoArr.AddElement(ResumoObj);
        Aux.DataSet.Next;
      end;
    except
      // Se a agregação de recebimentos falhar, mantém lista vazia
    end;

    PeriodoObj.AddPair('data_inicio', FormatDateTime('yyyy-mm-dd', DataInicio));
    PeriodoObj.AddPair('data_fim', FormatDateTime('yyyy-mm-dd', DataFim));

    TotaisObj.AddPair('total_geral', TJSONNumber.Create(TotalGeral));
    TotaisObj.AddPair('total_vista', TJSONNumber.Create(TotalVista));
    TotaisObj.AddPair('total_prazo', TJSONNumber.Create(TotalPrazo));
    TotaisObj.AddPair('total_lucro', TJSONNumber.Create(TotalLucro));
    TotaisObj.AddPair('quantidade_vendas', TJSONNumber.Create(VendasArr.Count));

    DataObj.AddPair('periodo', PeriodoObj);
    DataObj.AddPair('totais', TotaisObj);
    DataObj.AddPair('vendas', VendasArr);
    DataObj.AddPair('formas_pagamento', ResumoArr);

    Res.Status(THTTPStatus.OK)
      .Send<TJSONObject>(SuccessResponse(DataObj, 'Relatorio analitico de vendas carregado com sucesso.'));
  except
    on E: Exception do
      Res.Status(THTTPStatus.InternalServerError)
        .Send<TJSONObject>(ErrorResponse('Falha ao carregar relatorio analitico de vendas.', 'INTERNAL_ERROR', E.Message));
  end;
end;

// 1. RELATÓRIO DE VENDAS DIÁRIO
class procedure TRelatoriosController.VendasDiario(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query, Aux: iQuery;
  DataInicio, DataFim: TDate;
  DataObj, PeriodoObj, TotaisObj, ItemObj: TJSONObject;
  DiasArr: TJSONArray;
  TotalGeral, TotalVista, TotalPrazo, TotalLucro: Currency;
  TotalQtdVendas: Integer;
begin
  DataInicio := Date - 30;
  DataFim := Date;

  if Req.Query.ContainsKey('dataInicio') and
     (not ParseDateParam(Req.Query.Items['dataInicio'], DataInicio)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro dataInicio invalido. Use yyyy-mm-dd.', 'VALIDATION_ERROR'));
    Exit;
  end;

  if Req.Query.ContainsKey('dataFim') and
     (not ParseDateParam(Req.Query.Items['dataFim'], DataFim)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro dataFim invalido. Use yyyy-mm-dd.', 'VALIDATION_ERROR'));
    Exit;
  end;

  if DataFim < DataInicio then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('dataFim nao pode ser menor que dataInicio.', 'VALIDATION_ERROR'));
    Exit;
  end;

  Query := TDatabase.Query;
  Aux := TDatabase.Query;
  DataObj := TJSONObject.Create;
  PeriodoObj := TJSONObject.Create;
  TotaisObj := TJSONObject.Create;
  DiasArr := TJSONArray.Create;

  try
    Query.Clear;
    Query.Add('SELECT V.VEN_DATA, COUNT(DISTINCT V.VEN_CODIGO) AS QTD_VENDAS,');
    Query.Add('       COALESCE(SUM(VE.VE_VALOR), 0) AS TOTAL_VALOR,');
    Query.Add('       COALESCE(MAX(V.VEN_VALOR), 0) AS MAIOR_VENDA,');
    Query.Add('       COALESCE(SUM(VE.VE_LUCRO), 0) AS TOTAL_LUCRO');
    Query.Add('FROM VENDAS V');
    Query.Add('JOIN VEN_EST VE ON V.VEN_CODIGO = VE.VE_VEN');
    Query.Add('WHERE (V.VEN_DATAC = ''01/01/1900'' OR V.VEN_DATAC IS NULL)');
    Query.Add('  AND V.VEN_DATA BETWEEN :DATA1 AND :DATA2');
    Query.Add('GROUP BY V.VEN_DATA');
    Query.Add('ORDER BY V.VEN_DATA');
    Query.AddParam('DATA1', FormatDateTime('dd.mm.yyyy', DataInicio));
    Query.AddParam('DATA2', FormatDateTime('dd.mm.yyyy', DataFim));
    Query.Open;

    TotalGeral := 0;
    TotalLucro := 0;
    TotalQtdVendas := 0;

    Query.DataSet.First;
    while not Query.DataSet.Eof do
    begin
      ItemObj := TJSONObject.Create;
      ItemObj.AddPair('data', FormatDateTime('yyyy-mm-dd', Query.DataSet.FieldByName('VEN_DATA').AsDateTime));
      ItemObj.AddPair('data_formatada', FormatDateTime('dd/mm/yyyy', Query.DataSet.FieldByName('VEN_DATA').AsDateTime));
      ItemObj.AddPair('quantidade_vendas', TJSONNumber.Create(Query.DataSet.FieldByName('QTD_VENDAS').AsInteger));
      ItemObj.AddPair('total_valor', TJSONNumber.Create(Query.DataSet.FieldByName('TOTAL_VALOR').AsCurrency));
      ItemObj.AddPair('maior_venda', TJSONNumber.Create(Query.DataSet.FieldByName('MAIOR_VENDA').AsCurrency));
      ItemObj.AddPair('total_lucro', TJSONNumber.Create(Query.DataSet.FieldByName('TOTAL_LUCRO').AsCurrency));

      TotalGeral := TotalGeral + Query.DataSet.FieldByName('TOTAL_VALOR').AsCurrency;
      TotalLucro := TotalLucro + Query.DataSet.FieldByName('TOTAL_LUCRO').AsCurrency;
      TotalQtdVendas := TotalQtdVendas + Query.DataSet.FieldByName('QTD_VENDAS').AsInteger;

      DiasArr.AddElement(ItemObj);
      Query.DataSet.Next;
    end;

    // Totais à Vista e a Prazo
    TotalVista := 0;
    TotalPrazo := 0;
    try
      Aux.Clear;
      Aux.Add('SELECT');
      Aux.Add('  COALESCE(SUM(CASE WHEN FAT.FAT_TIPOPGM = 1 THEN VE.VE_VALOR ELSE 0 END), 0) AS TOTAL_VISTA,');
      Aux.Add('  COALESCE(SUM(CASE WHEN FAT.FAT_TIPOPGM <> 1 THEN VE.VE_VALOR ELSE 0 END), 0) AS TOTAL_PRAZO');
      Aux.Add('FROM VENDAS V');
      Aux.Add('JOIN VEN_EST VE ON V.VEN_CODIGO = VE.VE_VEN');
      Aux.Add('LEFT JOIN FATURAMENTOS FAT ON V.VEN_FAT = FAT.FAT_CODIGO');
      Aux.Add('WHERE (V.VEN_DATAC = ''01/01/1900'' OR V.VEN_DATAC IS NULL)');
      Aux.Add('  AND V.VEN_DATA BETWEEN :DATA1 AND :DATA2');
      Aux.AddParam('DATA1', FormatDateTime('dd.mm.yyyy', DataInicio));
      Aux.AddParam('DATA2', FormatDateTime('dd.mm.yyyy', DataFim));
      Aux.Open;

      TotalVista := Aux.DataSet.FieldByName('TOTAL_VISTA').AsCurrency;
      TotalPrazo := Aux.DataSet.FieldByName('TOTAL_PRAZO').AsCurrency;
    except
    end;

    PeriodoObj.AddPair('data_inicio', FormatDateTime('yyyy-mm-dd', DataInicio));
    PeriodoObj.AddPair('data_fim', FormatDateTime('yyyy-mm-dd', DataFim));

    TotaisObj.AddPair('total_geral', TJSONNumber.Create(TotalGeral));
    TotaisObj.AddPair('total_vista', TJSONNumber.Create(TotalVista));
    TotaisObj.AddPair('total_prazo', TJSONNumber.Create(TotalPrazo));
    TotaisObj.AddPair('total_lucro', TJSONNumber.Create(TotalLucro));
    TotaisObj.AddPair('quantidade_vendas', TJSONNumber.Create(TotalQtdVendas));

    DataObj.AddPair('periodo', PeriodoObj);
    DataObj.AddPair('totais', TotaisObj);
    DataObj.AddPair('dias', DiasArr);

    Res.Status(THTTPStatus.OK)
      .Send<TJSONObject>(SuccessResponse(DataObj, 'Relatorio diario de vendas carregado com sucesso.'));
  except
    on E: Exception do
      Res.Status(THTTPStatus.InternalServerError)
        .Send<TJSONObject>(ErrorResponse('Falha ao carregar relatorio diario de vendas.', 'INTERNAL_ERROR', E.Message));
  end;
end;

// 3. RELATÓRIO DE VENDAS POR GRUPO
class procedure TRelatoriosController.VendasPorGrupo(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query: iQuery;
  DataInicio, DataFim: TDate;
  DataObj, PeriodoObj, TotaisObj, ItemObj: TJSONObject;
  GruposArr: TJSONArray;
  TotalGeral, TotalLucro: Currency;
  TotalQuantidade: Double;
begin
  DataInicio := Date - 30;
  DataFim := Date;

  if Req.Query.ContainsKey('dataInicio') and
     (not ParseDateParam(Req.Query.Items['dataInicio'], DataInicio)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro dataInicio invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  if Req.Query.ContainsKey('dataFim') and
     (not ParseDateParam(Req.Query.Items['dataFim'], DataFim)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro dataFim invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  Query := TDatabase.Query;
  DataObj := TJSONObject.Create;
  PeriodoObj := TJSONObject.Create;
  TotaisObj := TJSONObject.Create;
  GruposArr := TJSONArray.Create;

  try
    Query.Clear;
    Query.Add('SELECT G.GRU_CODIGO, G.GRU_NOME,');
    Query.Add('       COALESCE(SUM(VE.VE_QUANTIDADE), 0) AS TOTAL_QTD,');
    Query.Add('       COALESCE(SUM(VE.VE_VALOR), 0) AS TOTAL_VALOR,');
    Query.Add('       COALESCE(SUM(VE.VE_LUCRO), 0) AS TOTAL_LUCRO');
    Query.Add('FROM VENDAS V');
    Query.Add('JOIN VEN_EST VE ON V.VEN_CODIGO = VE.VE_VEN');
    Query.Add('JOIN PRODUTOS P ON VE.VE_PRO = P.PRO_CODIGO');
    Query.Add('JOIN GRUPOS G ON P.PRO_GRU = G.GRU_CODIGO');
    Query.Add('WHERE (V.VEN_DATAC = ''01/01/1900'' OR V.VEN_DATAC IS NULL)');
    Query.Add('  AND V.VEN_DATA BETWEEN :DATA1 AND :DATA2');
    Query.Add('GROUP BY G.GRU_CODIGO, G.GRU_NOME');
    Query.Add('ORDER BY TOTAL_VALOR DESC');
    Query.AddParam('DATA1', FormatDateTime('dd.mm.yyyy', DataInicio));
    Query.AddParam('DATA2', FormatDateTime('dd.mm.yyyy', DataFim));
    Query.Open;

    TotalGeral := 0;
    TotalLucro := 0;
    TotalQuantidade := 0;

    Query.DataSet.First;
    while not Query.DataSet.Eof do
    begin
      ItemObj := TJSONObject.Create;
      ItemObj.AddPair('codigo', TJSONNumber.Create(Query.DataSet.FieldByName('GRU_CODIGO').AsInteger));
      ItemObj.AddPair('nome', Query.DataSet.FieldByName('GRU_NOME').AsString);
      ItemObj.AddPair('quantidade', TJSONNumber.Create(Query.DataSet.FieldByName('TOTAL_QTD').AsFloat));
      ItemObj.AddPair('total_valor', TJSONNumber.Create(Query.DataSet.FieldByName('TOTAL_VALOR').AsCurrency));
      ItemObj.AddPair('total_lucro', TJSONNumber.Create(Query.DataSet.FieldByName('TOTAL_LUCRO').AsCurrency));

      TotalGeral := TotalGeral + Query.DataSet.FieldByName('TOTAL_VALOR').AsCurrency;
      TotalLucro := TotalLucro + Query.DataSet.FieldByName('TOTAL_LUCRO').AsCurrency;
      TotalQuantidade := TotalQuantidade + Query.DataSet.FieldByName('TOTAL_QTD').AsFloat;

      GruposArr.AddElement(ItemObj);
      Query.DataSet.Next;
    end;

    PeriodoObj.AddPair('data_inicio', FormatDateTime('yyyy-mm-dd', DataInicio));
    PeriodoObj.AddPair('data_fim', FormatDateTime('yyyy-mm-dd', DataFim));

    TotaisObj.AddPair('total_geral', TJSONNumber.Create(TotalGeral));
    TotaisObj.AddPair('total_lucro', TJSONNumber.Create(TotalLucro));
    TotaisObj.AddPair('total_quantidade', TJSONNumber.Create(TotalQuantidade));

    DataObj.AddPair('periodo', PeriodoObj);
    DataObj.AddPair('totais', TotaisObj);
    DataObj.AddPair('grupos', GruposArr);

    Res.Status(THTTPStatus.OK)
      .Send<TJSONObject>(SuccessResponse(DataObj, 'Relatorio de vendas por grupo carregado com sucesso.'));
  except
    on E: Exception do
      Res.Status(THTTPStatus.InternalServerError)
        .Send<TJSONObject>(ErrorResponse('Falha ao carregar relatorio de vendas por grupo.', 'INTERNAL_ERROR', E.Message));
  end;
end;

// 4. RELATÓRIO DE VENDAS POR GRUPO ESPECÍFICO (GRUPO E)
class procedure TRelatoriosController.VendasPorGrupoEspecifico(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query: iQuery;
  DataInicio, DataFim: TDate;
  Grupo: Integer;
  DataObj, PeriodoObj, TotaisObj, ItemObj: TJSONObject;
  ProdutosArr: TJSONArray;
  TotalGeral, TotalLucro: Currency;
  TotalQuantidade: Double;
begin
  DataInicio := Date - 30;
  DataFim := Date;
  Grupo := 0;

  if Req.Query.ContainsKey('dataInicio') and
     (not ParseDateParam(Req.Query.Items['dataInicio'], DataInicio)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro dataInicio invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  if Req.Query.ContainsKey('dataFim') and
     (not ParseDateParam(Req.Query.Items['dataFim'], DataFim)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro dataFim invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  if Req.Query.ContainsKey('grupo') and
     (not TryStrToInt(Req.Query.Items['grupo'], Grupo)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro grupo invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  Query := TDatabase.Query;
  DataObj := TJSONObject.Create;
  PeriodoObj := TJSONObject.Create;
  TotaisObj := TJSONObject.Create;
  ProdutosArr := TJSONArray.Create;

  try
    Query.Clear;
    Query.Add('SELECT P.PRO_CODIGO, P.PRO_DESCRICAO, P.PRO_NOME, T.TAM_SIGLA,');
    Query.Add('       COALESCE(SUM(VE.VE_QUANTIDADE), 0) AS TOTAL_QTD,');
    Query.Add('       COALESCE(SUM(VE.VE_VALOR), 0) AS TOTAL_VALOR,');
    Query.Add('       COALESCE(SUM(VE.VE_LUCRO), 0) AS TOTAL_LUCRO');
    Query.Add('FROM PRODUTOS P');
    Query.Add('JOIN VEN_EST VE ON VE.VE_PRO = P.PRO_CODIGO');
    Query.Add('JOIN VENDAS V ON VE.VE_VEN = V.VEN_CODIGO');
    Query.Add('JOIN GRUPOS G ON P.PRO_GRU = G.GRU_CODIGO');
    Query.Add('LEFT JOIN GRADES GR ON VE.VE_GRA = GR.GRA_CODIGO');
    Query.Add('LEFT JOIN TAMANHOS T ON GR.GRA_TAM = T.TAM_CODIGO');
    Query.Add('WHERE (V.VEN_DATAC = ''01/01/1900'' OR V.VEN_DATAC IS NULL)');
    Query.Add('  AND V.VEN_DATA BETWEEN :DATA1 AND :DATA2');
    if Grupo > 0 then
    begin
      Query.Add('  AND G.GRU_CODIGO = :GRU_CODIGO');
      Query.AddParam('GRU_CODIGO', Grupo);
    end;
    Query.Add('GROUP BY P.PRO_CODIGO, P.PRO_DESCRICAO, P.PRO_NOME, T.TAM_SIGLA');
    Query.Add('ORDER BY TOTAL_VALOR DESC');
    Query.AddParam('DATA1', FormatDateTime('dd.mm.yyyy', DataInicio));
    Query.AddParam('DATA2', FormatDateTime('dd.mm.yyyy', DataFim));
    Query.Open;

    TotalGeral := 0;
    TotalLucro := 0;
    TotalQuantidade := 0;

    Query.DataSet.First;
    while not Query.DataSet.Eof do
    begin
      ItemObj := TJSONObject.Create;
      ItemObj.AddPair('codigo', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_CODIGO').AsInteger));
      ItemObj.AddPair('nome', Query.DataSet.FieldByName('PRO_NOME').AsString);
      ItemObj.AddPair('descricao', Query.DataSet.FieldByName('PRO_DESCRICAO').AsString);
      ItemObj.AddPair('tamanho', Query.DataSet.FieldByName('TAM_SIGLA').AsString);
      ItemObj.AddPair('quantidade', TJSONNumber.Create(Query.DataSet.FieldByName('TOTAL_QTD').AsFloat));
      ItemObj.AddPair('total_valor', TJSONNumber.Create(Query.DataSet.FieldByName('TOTAL_VALOR').AsCurrency));
      ItemObj.AddPair('total_lucro', TJSONNumber.Create(Query.DataSet.FieldByName('TOTAL_LUCRO').AsCurrency));

      TotalGeral := TotalGeral + Query.DataSet.FieldByName('TOTAL_VALOR').AsCurrency;
      TotalLucro := TotalLucro + Query.DataSet.FieldByName('TOTAL_LUCRO').AsCurrency;
      TotalQuantidade := TotalQuantidade + Query.DataSet.FieldByName('TOTAL_QTD').AsFloat;

      ProdutosArr.AddElement(ItemObj);
      Query.DataSet.Next;
    end;

    PeriodoObj.AddPair('data_inicio', FormatDateTime('yyyy-mm-dd', DataInicio));
    PeriodoObj.AddPair('data_fim', FormatDateTime('yyyy-mm-dd', DataFim));

    TotaisObj.AddPair('total_geral', TJSONNumber.Create(TotalGeral));
    TotaisObj.AddPair('total_lucro', TJSONNumber.Create(TotalLucro));
    TotaisObj.AddPair('total_quantidade', TJSONNumber.Create(TotalQuantidade));

    DataObj.AddPair('periodo', PeriodoObj);
    DataObj.AddPair('totais', TotaisObj);
    DataObj.AddPair('produtos', ProdutosArr);

    Res.Status(THTTPStatus.OK)
      .Send<TJSONObject>(SuccessResponse(DataObj, 'Relatorio de vendas por grupo especifico carregado com sucesso.'));
  except
    on E: Exception do
      Res.Status(THTTPStatus.InternalServerError)
        .Send<TJSONObject>(ErrorResponse('Falha ao carregar relatorio de grupo especifico.', 'INTERNAL_ERROR', E.Message));
  end;
end;

// 5. RELATÓRIO DE VENDAS POR PRODUTO
class procedure TRelatoriosController.VendasPorProduto(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query: iQuery;
  DataInicio, DataFim: TDate;
  Produto: Integer;
  DataObj, PeriodoObj, TotaisObj, ItemObj: TJSONObject;
  VendasArr: TJSONArray;
  TotalGeral, TotalLucro: Currency;
  TotalQuantidade: Double;
begin
  DataInicio := Date - 30;
  DataFim := Date;
  Produto := 0;

  if Req.Query.ContainsKey('dataInicio') and
     (not ParseDateParam(Req.Query.Items['dataInicio'], DataInicio)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro dataInicio invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  if Req.Query.ContainsKey('dataFim') and
     (not ParseDateParam(Req.Query.Items['dataFim'], DataFim)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro dataFim invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  if Req.Query.ContainsKey('produto') and
     (not TryStrToInt(Req.Query.Items['produto'], Produto)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro produto invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  Query := TDatabase.Query;
  DataObj := TJSONObject.Create;
  PeriodoObj := TJSONObject.Create;
  TotaisObj := TJSONObject.Create;
  VendasArr := TJSONArray.Create;

  try
    Query.Clear;
    Query.Add('SELECT P.PRO_CODIGO, P.PRO_NOME, P.PRO_DESCRICAO, C.CLI_NOME,');
    Query.Add('       V.VEN_CODIGO, V.VEN_DATA, V.VEN_HORA,');
    Query.Add('       VE.VE_QUANTIDADE, VE.VE_VALOR, VE.VE_LUCRO, T.TAM_SIGLA');
    Query.Add('FROM VENDAS V');
    Query.Add('JOIN VEN_EST VE ON VE.VE_VEN = V.VEN_CODIGO');
    Query.Add('JOIN PRODUTOS P ON VE.VE_PRO = P.PRO_CODIGO');
    Query.Add('LEFT JOIN CLIENTES C ON V.VEN_CLI = C.CLI_CODIGO');
    Query.Add('LEFT JOIN GRADES GR ON VE.VE_GRA = GR.GRA_CODIGO');
    Query.Add('LEFT JOIN TAMANHOS T ON GR.GRA_TAM = T.TAM_CODIGO');
    Query.Add('WHERE (V.VEN_DATAC = ''01/01/1900'' OR V.VEN_DATAC IS NULL)');
    Query.Add('  AND V.VEN_DATA BETWEEN :DATA1 AND :DATA2');
    if Produto > 0 then
    begin
      Query.Add('  AND P.PRO_CODIGO = :PRO_CODIGO');
      Query.AddParam('PRO_CODIGO', Produto);
    end;
    Query.Add('ORDER BY V.VEN_DATA DESC, V.VEN_CODIGO DESC');
    Query.AddParam('DATA1', FormatDateTime('dd.mm.yyyy', DataInicio));
    Query.AddParam('DATA2', FormatDateTime('dd.mm.yyyy', DataFim));
    Query.Open;

    TotalGeral := 0;
    TotalLucro := 0;
    TotalQuantidade := 0;

    Query.DataSet.First;
    while not Query.DataSet.Eof do
    begin
      ItemObj := TJSONObject.Create;
      ItemObj.AddPair('venda_codigo', TJSONNumber.Create(Query.DataSet.FieldByName('VEN_CODIGO').AsInteger));
      ItemObj.AddPair('data', FormatDateTime('yyyy-mm-dd', Query.DataSet.FieldByName('VEN_DATA').AsDateTime));
      ItemObj.AddPair('hora', Query.DataSet.FieldByName('VEN_HORA').AsString);
      ItemObj.AddPair('cliente', Query.DataSet.FieldByName('CLI_NOME').AsString);
      ItemObj.AddPair('produto_codigo', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_CODIGO').AsInteger));
      ItemObj.AddPair('produto_nome', Query.DataSet.FieldByName('PRO_NOME').AsString);
      ItemObj.AddPair('tamanho', Query.DataSet.FieldByName('TAM_SIGLA').AsString);
      ItemObj.AddPair('quantidade', TJSONNumber.Create(Query.DataSet.FieldByName('VE_QUANTIDADE').AsFloat));
      ItemObj.AddPair('valor_unitario', TJSONNumber.Create(Query.DataSet.FieldByName('VE_VALOR').AsCurrency));
      ItemObj.AddPair('total', TJSONNumber.Create(Query.DataSet.FieldByName('VE_QUANTIDADE').AsFloat * Query.DataSet.FieldByName('VE_VALOR').AsCurrency));
      ItemObj.AddPair('lucro', TJSONNumber.Create(Query.DataSet.FieldByName('VE_LUCRO').AsCurrency));

      TotalGeral := TotalGeral + (Query.DataSet.FieldByName('VE_QUANTIDADE').AsFloat * Query.DataSet.FieldByName('VE_VALOR').AsCurrency);
      TotalLucro := TotalLucro + Query.DataSet.FieldByName('VE_LUCRO').AsCurrency;
      TotalQuantidade := TotalQuantidade + Query.DataSet.FieldByName('VE_QUANTIDADE').AsFloat;

      VendasArr.AddElement(ItemObj);
      Query.DataSet.Next;
    end;

    PeriodoObj.AddPair('data_inicio', FormatDateTime('yyyy-mm-dd', DataInicio));
    PeriodoObj.AddPair('data_fim', FormatDateTime('yyyy-mm-dd', DataFim));

    TotaisObj.AddPair('total_geral', TJSONNumber.Create(TotalGeral));
    TotaisObj.AddPair('total_lucro', TJSONNumber.Create(TotalLucro));
    TotaisObj.AddPair('total_quantidade', TJSONNumber.Create(TotalQuantidade));

    DataObj.AddPair('periodo', PeriodoObj);
    DataObj.AddPair('totais', TotaisObj);
    DataObj.AddPair('vendas', VendasArr);

    Res.Status(THTTPStatus.OK)
      .Send<TJSONObject>(SuccessResponse(DataObj, 'Relatorio de vendas por produto carregado com sucesso.'));
  except
    on E: Exception do
      Res.Status(THTTPStatus.InternalServerError)
        .Send<TJSONObject>(ErrorResponse('Falha ao carregar relatorio por produto.', 'INTERNAL_ERROR', E.Message));
  end;
end;

// 6. RELATÓRIO DE VENDAS POR CLIENTE
class procedure TRelatoriosController.VendasPorCliente(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query: iQuery;
  DataInicio, DataFim: TDate;
  Cliente: Integer;
  DataObj, PeriodoObj, TotaisObj, ItemObj: TJSONObject;
  VendasArr: TJSONArray;
  TotalGeral, TotalLucro: Currency;
  TotalQuantidade: Double;
begin
  DataInicio := Date - 30;
  DataFim := Date;
  Cliente := 0;

  if Req.Query.ContainsKey('dataInicio') and
     (not ParseDateParam(Req.Query.Items['dataInicio'], DataInicio)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro dataInicio invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  if Req.Query.ContainsKey('dataFim') and
     (not ParseDateParam(Req.Query.Items['dataFim'], DataFim)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro dataFim invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  if Req.Query.ContainsKey('cliente') and
     (not TryStrToInt(Req.Query.Items['cliente'], Cliente)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro cliente invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  Query := TDatabase.Query;
  DataObj := TJSONObject.Create;
  PeriodoObj := TJSONObject.Create;
  TotaisObj := TJSONObject.Create;
  VendasArr := TJSONArray.Create;

  try
    Query.Clear;
    Query.Add('SELECT P.PRO_CODIGO, P.PRO_DESCRICAO, P.PRO_NOME, T.TAM_SIGLA,');
    Query.Add('       V.VEN_DATA, V.VEN_CODIGO, C.CLI_NOME,');
    Query.Add('       COALESCE(SUM(VE.VE_QUANTIDADE), 0) AS QTD,');
    Query.Add('       COALESCE(SUM(VE.VE_VALOR), 0) AS TOTAL_VALOR,');
    Query.Add('       COALESCE(SUM(VE.VE_LUCRO), 0) AS TOTAL_LUCRO');
    Query.Add('FROM PRODUTOS P');
    Query.Add('JOIN VEN_EST VE ON VE.VE_PRO = P.PRO_CODIGO');
    Query.Add('JOIN VENDAS V ON VE.VE_VEN = V.VEN_CODIGO');
    Query.Add('LEFT JOIN CLIENTES C ON V.VEN_CLI = C.CLI_CODIGO');
    Query.Add('LEFT JOIN GRADES GR ON VE.VE_GRA = GR.GRA_CODIGO');
    Query.Add('LEFT JOIN TAMANHOS T ON GR.GRA_TAM = T.TAM_CODIGO');
    Query.Add('WHERE (V.VEN_DATAC = ''01/01/1900'' OR V.VEN_DATAC IS NULL)');
    Query.Add('  AND V.VEN_DATA BETWEEN :DATA1 AND :DATA2');
    if Cliente > 0 then
    begin
      Query.Add('  AND V.VEN_CLI = :CLI_CODIGO');
      Query.AddParam('CLI_CODIGO', Cliente);
    end;
    Query.Add('GROUP BY P.PRO_CODIGO, P.PRO_DESCRICAO, P.PRO_NOME, T.TAM_SIGLA, V.VEN_DATA, V.VEN_CODIGO, C.CLI_NOME');
    Query.Add('ORDER BY V.VEN_DATA DESC, P.PRO_DESCRICAO');
    Query.AddParam('DATA1', FormatDateTime('dd.mm.yyyy', DataInicio));
    Query.AddParam('DATA2', FormatDateTime('dd.mm.yyyy', DataFim));
    Query.Open;

    TotalGeral := 0;
    TotalLucro := 0;
    TotalQuantidade := 0;

    Query.DataSet.First;
    while not Query.DataSet.Eof do
    begin
      ItemObj := TJSONObject.Create;
      ItemObj.AddPair('venda_codigo', TJSONNumber.Create(Query.DataSet.FieldByName('VEN_CODIGO').AsInteger));
      ItemObj.AddPair('data', FormatDateTime('yyyy-mm-dd', Query.DataSet.FieldByName('VEN_DATA').AsDateTime));
      ItemObj.AddPair('cliente_nome', Query.DataSet.FieldByName('CLI_NOME').AsString);
      ItemObj.AddPair('produto_codigo', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_CODIGO').AsInteger));
      ItemObj.AddPair('produto_nome', Query.DataSet.FieldByName('PRO_NOME').AsString);
      ItemObj.AddPair('tamanho', Query.DataSet.FieldByName('TAM_SIGLA').AsString);
      ItemObj.AddPair('quantidade', TJSONNumber.Create(Query.DataSet.FieldByName('QTD').AsFloat));
      ItemObj.AddPair('total_valor', TJSONNumber.Create(Query.DataSet.FieldByName('TOTAL_VALOR').AsCurrency));
      ItemObj.AddPair('total_lucro', TJSONNumber.Create(Query.DataSet.FieldByName('TOTAL_LUCRO').AsCurrency));

      TotalGeral := TotalGeral + Query.DataSet.FieldByName('TOTAL_VALOR').AsCurrency;
      TotalLucro := TotalLucro + Query.DataSet.FieldByName('TOTAL_LUCRO').AsCurrency;
      TotalQuantidade := TotalQuantidade + Query.DataSet.FieldByName('QTD').AsFloat;

      VendasArr.AddElement(ItemObj);
      Query.DataSet.Next;
    end;

    PeriodoObj.AddPair('data_inicio', FormatDateTime('yyyy-mm-dd', DataInicio));
    PeriodoObj.AddPair('data_fim', FormatDateTime('yyyy-mm-dd', DataFim));

    TotaisObj.AddPair('total_geral', TJSONNumber.Create(TotalGeral));
    TotaisObj.AddPair('total_lucro', TJSONNumber.Create(TotalLucro));
    TotaisObj.AddPair('total_quantidade', TJSONNumber.Create(TotalQuantidade));

    DataObj.AddPair('periodo', PeriodoObj);
    DataObj.AddPair('totais', TotaisObj);
    DataObj.AddPair('vendas', VendasArr);

    Res.Status(THTTPStatus.OK)
      .Send<TJSONObject>(SuccessResponse(DataObj, 'Relatorio de compras por cliente carregado com sucesso.'));
  except
    on E: Exception do
      Res.Status(THTTPStatus.InternalServerError)
        .Send<TJSONObject>(ErrorResponse('Falha ao carregar relatorio por cliente.', 'INTERNAL_ERROR', E.Message));
  end;
end;

// 7. RELATÓRIO DE VENDAS POR VENDEDOR
class procedure TRelatoriosController.VendasPorVendedor(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query: iQuery;
  DataInicio, DataFim: TDate;
  Vendedor: Integer;
  DataObj, PeriodoObj, TotaisObj, ItemObj: TJSONObject;
  VendasArr: TJSONArray;
  TotalGeral, TotalComissao: Currency;
  TotalQtd: Integer;
begin
  DataInicio := Date - 30;
  DataFim := Date;
  Vendedor := 0;

  if Req.Query.ContainsKey('dataInicio') and
     (not ParseDateParam(Req.Query.Items['dataInicio'], DataInicio)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro dataInicio invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  if Req.Query.ContainsKey('dataFim') and
     (not ParseDateParam(Req.Query.Items['dataFim'], DataFim)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro dataFim invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  if Req.Query.ContainsKey('vendedor') and
     (not TryStrToInt(Req.Query.Items['vendedor'], Vendedor)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro vendedor invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  Query := TDatabase.Query;
  DataObj := TJSONObject.Create;
  PeriodoObj := TJSONObject.Create;
  TotaisObj := TJSONObject.Create;
  VendasArr := TJSONArray.Create;

  try
    Query.Clear;
    Query.Add('SELECT V.VEN_CODIGO, V.VEN_DATA, C.CLI_NOME, F.FUN_CODIGO, F.FUN_NOME AS VENDEDOR,');
    Query.Add('       COALESCE(SUM(VE.VE_VALOR), 0) AS VALOR,');
    Query.Add('       COALESCE(SUM(V.VEN_DIFERENCA), 0) AS VALOR_COMISSAO,');
    Query.Add('       FAT.FAT_TIPOPGM');
    Query.Add('FROM VENDAS V');
    Query.Add('JOIN VEN_EST VE ON V.VEN_CODIGO = VE.VE_VEN');
    Query.Add('LEFT JOIN CLIENTES C ON V.VEN_CLI = C.CLI_CODIGO');
    Query.Add('LEFT JOIN FUNCIONARIOS F ON V.VEN_FUN = F.FUN_CODIGO');
    Query.Add('LEFT JOIN FATURAMENTOS FAT ON V.VEN_FAT = FAT.FAT_CODIGO');
    Query.Add('WHERE (V.VEN_DATAC = ''01/01/1900'' OR V.VEN_DATAC IS NULL)');
    Query.Add('  AND V.VEN_DATA BETWEEN :DATA1 AND :DATA2');
    if Vendedor > 0 then
    begin
      Query.Add('  AND V.VEN_FUN = :VENDEDOR');
      Query.AddParam('VENDEDOR', Vendedor);
    end;
    Query.Add('GROUP BY V.VEN_CODIGO, V.VEN_DATA, C.CLI_NOME, F.FUN_CODIGO, F.FUN_NOME, FAT.FAT_TIPOPGM');
    Query.Add('ORDER BY V.VEN_DATA DESC, V.VEN_CODIGO DESC');
    Query.AddParam('DATA1', FormatDateTime('dd.mm.yyyy', DataInicio));
    Query.AddParam('DATA2', FormatDateTime('dd.mm.yyyy', DataFim));
    Query.Open;

    TotalGeral := 0;
    TotalComissao := 0;
    TotalQtd := 0;

    Query.DataSet.First;
    while not Query.DataSet.Eof do
    begin
      ItemObj := TJSONObject.Create;
      ItemObj.AddPair('venda_codigo', TJSONNumber.Create(Query.DataSet.FieldByName('VEN_CODIGO').AsInteger));
      ItemObj.AddPair('data', FormatDateTime('yyyy-mm-dd', Query.DataSet.FieldByName('VEN_DATA').AsDateTime));
      ItemObj.AddPair('cliente', Query.DataSet.FieldByName('CLI_NOME').AsString);
      ItemObj.AddPair('vendedor_codigo', TJSONNumber.Create(Query.DataSet.FieldByName('FUN_CODIGO').AsInteger));
      ItemObj.AddPair('vendedor_nome', Query.DataSet.FieldByName('VENDEDOR').AsString);
      ItemObj.AddPair('valor', TJSONNumber.Create(Query.DataSet.FieldByName('VALOR').AsCurrency));
      ItemObj.AddPair('valor_comissao', TJSONNumber.Create(Query.DataSet.FieldByName('VALOR_COMISSAO').AsCurrency));
      ItemObj.AddPair('tipo_pgm', TJSONNumber.Create(Query.DataSet.FieldByName('FAT_TIPOPGM').AsInteger));

      TotalGeral := TotalGeral + Query.DataSet.FieldByName('VALOR').AsCurrency;
      TotalComissao := TotalComissao + Query.DataSet.FieldByName('VALOR_COMISSAO').AsCurrency;
      Inc(TotalQtd);

      VendasArr.AddElement(ItemObj);
      Query.DataSet.Next;
    end;

    PeriodoObj.AddPair('data_inicio', FormatDateTime('yyyy-mm-dd', DataInicio));
    PeriodoObj.AddPair('data_fim', FormatDateTime('yyyy-mm-dd', DataFim));

    TotaisObj.AddPair('total_geral', TJSONNumber.Create(TotalGeral));
    TotaisObj.AddPair('total_comissao', TJSONNumber.Create(TotalComissao));
    TotaisObj.AddPair('quantidade_vendas', TJSONNumber.Create(TotalQtd));

    DataObj.AddPair('periodo', PeriodoObj);
    DataObj.AddPair('totais', TotaisObj);
    DataObj.AddPair('vendas', VendasArr);

    Res.Status(THTTPStatus.OK)
      .Send<TJSONObject>(SuccessResponse(DataObj, 'Relatorio de vendas por vendedor carregado com sucesso.'));
  except
    on E: Exception do
      Res.Status(THTTPStatus.InternalServerError)
        .Send<TJSONObject>(ErrorResponse('Falha ao carregar relatorio por vendedor.', 'INTERNAL_ERROR', E.Message));
  end;
end;

// 8. RELATÓRIO DE COMISSÃO POR VENDEDOR
class procedure TRelatoriosController.ComissaoVendedor(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query: iQuery;
  DataInicio, DataFim: TDate;
  Vendedor: Integer;
  DataObj, PeriodoObj, TotaisObj, ItemObj: TJSONObject;
  ComissoesArr: TJSONArray;
  TotalRecebido, TotalComissao: Currency;
begin
  DataInicio := Date - 30;
  DataFim := Date;
  Vendedor := 0;

  if Req.Query.ContainsKey('dataInicio') and
     (not ParseDateParam(Req.Query.Items['dataInicio'], DataInicio)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro dataInicio invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  if Req.Query.ContainsKey('dataFim') and
     (not ParseDateParam(Req.Query.Items['dataFim'], DataFim)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro dataFim invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  if Req.Query.ContainsKey('vendedor') and
     (not TryStrToInt(Req.Query.Items['vendedor'], Vendedor)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro vendedor invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  Query := TDatabase.Query;
  DataObj := TJSONObject.Create;
  PeriodoObj := TJSONObject.Create;
  TotaisObj := TJSONObject.Create;
  ComissoesArr := TJSONArray.Create;

  try
    Query.Clear;
    Query.Add('SELECT V.VEN_DATA, C.CLI_NOME, FAT.FAT_CODIGO, RP.RP_DATAPGM, F.FUN_NOME, F.FUN_COMISSAO,');
    Query.Add('       COALESCE(SUM(RP.RP_DINHEIRO + RP.RP_CHEQUE), 0) AS VLR_RECEBIDO,');
    Query.Add('       COALESCE(SUM((RP.RP_DINHEIRO + RP.RP_CHEQUE) * F.FUN_COMISSAO / 100), 0) AS VLR_COMISSAO');
    Query.Add('FROM CLIENTES C, VENDAS V, FUNCIONARIOS F, FATURAMENTOS FAT, RECEBIMENTOS REC, REC_PGM RP');
    Query.Add('WHERE FAT.FAT_TIPO = 1 AND FAT.FAT_CLI = C.CLI_CODIGO AND FAT.FAT_CODIGO = V.VEN_FAT');
    Query.Add('  AND FAT.FAT_CODIGO = REC.REC_FAT AND RP.RP_REC = REC.REC_CODIGO');
    Query.Add('  AND V.VEN_FUN = F.FUN_CODIGO');
    if Vendedor > 0 then
    begin
      Query.Add('  AND F.FUN_CODIGO = :VENDEDOR');
      Query.AddParam('VENDEDOR', Vendedor);
    end;
    Query.Add('  AND RP.RP_DATAPGM BETWEEN :DATA1 AND :DATA2');
    Query.Add('  AND (V.VEN_DATAC = ''01/01/1900'' OR V.VEN_DATAC IS NULL)');
    Query.Add('GROUP BY V.VEN_DATA, C.CLI_NOME, FAT.FAT_CODIGO, F.FUN_COMISSAO, F.FUN_NOME, RP.RP_DATAPGM');
    Query.Add('ORDER BY V.VEN_DATA, RP.RP_DATAPGM');
    Query.AddParam('DATA1', FormatDateTime('dd.mm.yyyy', DataInicio));
    Query.AddParam('DATA2', FormatDateTime('dd.mm.yyyy', DataFim));
    Query.Open;

    TotalRecebido := 0;
    TotalComissao := 0;

    Query.DataSet.First;
    while not Query.DataSet.Eof do
    begin
      ItemObj := TJSONObject.Create;
      ItemObj.AddPair('data_venda', FormatDateTime('yyyy-mm-dd', Query.DataSet.FieldByName('VEN_DATA').AsDateTime));
      ItemObj.AddPair('data_pagamento', FormatDateTime('yyyy-mm-dd', Query.DataSet.FieldByName('RP_DATAPGM').AsDateTime));
      ItemObj.AddPair('cliente', Query.DataSet.FieldByName('CLI_NOME').AsString);
      ItemObj.AddPair('faturamento_codigo', TJSONNumber.Create(Query.DataSet.FieldByName('FAT_CODIGO').AsInteger));
      ItemObj.AddPair('vendedor_nome', Query.DataSet.FieldByName('FUN_NOME').AsString);
      ItemObj.AddPair('percentual_comissao', TJSONNumber.Create(Query.DataSet.FieldByName('FUN_COMISSAO').AsFloat));
      ItemObj.AddPair('valor_recebido', TJSONNumber.Create(Query.DataSet.FieldByName('VLR_RECEBIDO').AsCurrency));
      ItemObj.AddPair('valor_comissao', TJSONNumber.Create(Query.DataSet.FieldByName('VLR_COMISSAO').AsCurrency));

      TotalRecebido := TotalRecebido + Query.DataSet.FieldByName('VLR_RECEBIDO').AsCurrency;
      TotalComissao := TotalComissao + Query.DataSet.FieldByName('VLR_COMISSAO').AsCurrency;

      ComissoesArr.AddElement(ItemObj);
      Query.DataSet.Next;
    end;

    PeriodoObj.AddPair('data_inicio', FormatDateTime('yyyy-mm-dd', DataInicio));
    PeriodoObj.AddPair('data_fim', FormatDateTime('yyyy-mm-dd', DataFim));

    TotaisObj.AddPair('total_recebido', TJSONNumber.Create(TotalRecebido));
    TotaisObj.AddPair('total_comissao', TJSONNumber.Create(TotalComissao));

    DataObj.AddPair('periodo', PeriodoObj);
    DataObj.AddPair('totais', TotaisObj);
    DataObj.AddPair('comissoes', ComissoesArr);

    Res.Status(THTTPStatus.OK)
      .Send<TJSONObject>(SuccessResponse(DataObj, 'Relatorio de comissao por vendedor carregado com sucesso.'));
  except
    on E: Exception do
      Res.Status(THTTPStatus.InternalServerError)
        .Send<TJSONObject>(ErrorResponse('Falha ao carregar relatorio de comissoes.', 'INTERNAL_ERROR', E.Message));
  end;
end;

// 9. RELATÓRIO DE MÉDIA POR TICKETS
class procedure TRelatoriosController.MediaTickets(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query: iQuery;
  DataInicio, DataFim: TDate;
  DataObj, PeriodoObj, TotaisObj, ItemObj: TJSONObject;
  TicketsArr: TJSONArray;
  TotalFaturamento, TicketMedioGeral: Currency;
  TotalTickets: Integer;
begin
  DataInicio := Date - 30;
  DataFim := Date;

  if Req.Query.ContainsKey('dataInicio') and
     (not ParseDateParam(Req.Query.Items['dataInicio'], DataInicio)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro dataInicio invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  if Req.Query.ContainsKey('dataFim') and
     (not ParseDateParam(Req.Query.Items['dataFim'], DataFim)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro dataFim invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  Query := TDatabase.Query;
  DataObj := TJSONObject.Create;
  PeriodoObj := TJSONObject.Create;
  TotaisObj := TJSONObject.Create;
  TicketsArr := TJSONArray.Create;

  try
    Query.Clear;
    Query.Add('SELECT V.VEN_DATA, COUNT(DISTINCT V.VEN_CODIGO) AS QTD_TICKETS,');
    Query.Add('       COALESCE(SUM(V.VEN_VALOR), 0) AS TOTAL_VALOR,');
    Query.Add('       COALESCE(SUM(V.VEN_VALOR) / NULLIF(COUNT(DISTINCT V.VEN_CODIGO), 0), 0) AS TICKET_MEDIO');
    Query.Add('FROM VENDAS V');
    Query.Add('WHERE (V.VEN_DATAC = ''01/01/1900'' OR V.VEN_DATAC IS NULL)');
    Query.Add('  AND V.VEN_DATA BETWEEN :DATA1 AND :DATA2');
    Query.Add('GROUP BY V.VEN_DATA');
    Query.Add('ORDER BY V.VEN_DATA');
    Query.AddParam('DATA1', FormatDateTime('dd.mm.yyyy', DataInicio));
    Query.AddParam('DATA2', FormatDateTime('dd.mm.yyyy', DataFim));
    Query.Open;

    TotalFaturamento := 0;
    TotalTickets := 0;

    Query.DataSet.First;
    while not Query.DataSet.Eof do
    begin
      ItemObj := TJSONObject.Create;
      ItemObj.AddPair('data', FormatDateTime('yyyy-mm-dd', Query.DataSet.FieldByName('VEN_DATA').AsDateTime));
      ItemObj.AddPair('data_formatada', FormatDateTime('dd/mm/yyyy', Query.DataSet.FieldByName('VEN_DATA').AsDateTime));
      ItemObj.AddPair('quantidade_tickets', TJSONNumber.Create(Query.DataSet.FieldByName('QTD_TICKETS').AsInteger));
      ItemObj.AddPair('total_valor', TJSONNumber.Create(Query.DataSet.FieldByName('TOTAL_VALOR').AsCurrency));
      ItemObj.AddPair('ticket_medio', TJSONNumber.Create(Query.DataSet.FieldByName('TICKET_MEDIO').AsCurrency));

      TotalFaturamento := TotalFaturamento + Query.DataSet.FieldByName('TOTAL_VALOR').AsCurrency;
      TotalTickets := TotalTickets + Query.DataSet.FieldByName('QTD_TICKETS').AsInteger;

      TicketsArr.AddElement(ItemObj);
      Query.DataSet.Next;
    end;

    if TotalTickets > 0 then
      TicketMedioGeral := TotalFaturamento / TotalTickets
    else
      TicketMedioGeral := 0;

    PeriodoObj.AddPair('data_inicio', FormatDateTime('yyyy-mm-dd', DataInicio));
    PeriodoObj.AddPair('data_fim', FormatDateTime('yyyy-mm-dd', DataFim));

    TotaisObj.AddPair('total_faturamento', TJSONNumber.Create(TotalFaturamento));
    TotaisObj.AddPair('total_tickets', TJSONNumber.Create(TotalTickets));
    TotaisObj.AddPair('ticket_medio_geral', TJSONNumber.Create(TicketMedioGeral));

    DataObj.AddPair('periodo', PeriodoObj);
    DataObj.AddPair('totais', TotaisObj);
    DataObj.AddPair('diario', TicketsArr);

    Res.Status(THTTPStatus.OK)
      .Send<TJSONObject>(SuccessResponse(DataObj, 'Relatorio de media por tickets carregado com sucesso.'));
  except
    on E: Exception do
      Res.Status(THTTPStatus.InternalServerError)
        .Send<TJSONObject>(ErrorResponse('Falha ao carregar relatorio de media por tickets.', 'INTERNAL_ERROR', E.Message));
  end;
end;

class procedure TRelatoriosController.NFCeEmitidas(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query, Aux: iQuery;
  DataInicio, DataFim: TDate;
  DataObj, PeriodoObj, TotaisObj, ItemObj, ResumoObj: TJSONObject;
  NfceArr, TotaisCfopArr: TJSONArray;
begin
  DataInicio := Date - 7;
  DataFim := Date;

  if Req.Query.ContainsKey('dataInicio') and
     (not ParseDateParam(Req.Query.Items['dataInicio'], DataInicio)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro dataInicio invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  if Req.Query.ContainsKey('dataFim') and
     (not ParseDateParam(Req.Query.Items['dataFim'], DataFim)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro dataFim invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  Query := TDatabase.Query;
  Aux := TDatabase.Query;
  DataObj := TJSONObject.Create;
  PeriodoObj := TJSONObject.Create;
  TotaisObj := TJSONObject.Create;
  ResumoObj := TJSONObject.Create;
  NfceArr := TJSONArray.Create;
  TotaisCfopArr := TJSONArray.Create;

  try
    Query.Clear;
    Query.Add('SELECT NFC_CODIGO, NFC_DATA, NFC_VALOR, NFC_CHAVE, NFC_NUMERO, NFC_SITUACAO_NFCE, NFC_PROTOCOLO, NFC_CFOP');
    Query.Add('FROM NFC');
    Query.Add('WHERE NFC_DATAC IS NULL AND NFC_SITUACAO_NFCE = ''AUTORIZADA''');
    Query.Add('  AND NFC_DATA BETWEEN :DATA_INI AND :DATA_FIM');
    Query.Add('ORDER BY NFC_NUMERO DESC');
    Query.AddParam('DATA_INI', FormatDateTime('dd.mm.yyyy', DataInicio));
    Query.AddParam('DATA_FIM', FormatDateTime('dd.mm.yyyy', DataFim));
    Query.Open;

    Query.DataSet.First;
    while not Query.DataSet.Eof do
    begin
      ItemObj := TJSONObject.Create;
      ItemObj.AddPair('codigo', TJSONNumber.Create(Query.DataSet.FieldByName('NFC_CODIGO').AsInteger));
      ItemObj.AddPair('numero', TJSONNumber.Create(Query.DataSet.FieldByName('NFC_NUMERO').AsInteger));
      ItemObj.AddPair('data', FormatDateTime('yyyy-mm-dd', Query.DataSet.FieldByName('NFC_DATA').AsDateTime));
      ItemObj.AddPair('valor', TJSONNumber.Create(Query.DataSet.FieldByName('NFC_VALOR').AsCurrency));
      ItemObj.AddPair('chave', Query.DataSet.FieldByName('NFC_CHAVE').AsString);
      ItemObj.AddPair('protocolo', Query.DataSet.FieldByName('NFC_PROTOCOLO').AsString);
      ItemObj.AddPair('situacao', Query.DataSet.FieldByName('NFC_SITUACAO_NFCE').AsString);
      ItemObj.AddPair('cfop', Query.DataSet.FieldByName('NFC_CFOP').AsString);
      NfceArr.AddElement(ItemObj);
      Query.DataSet.Next;
    end;

    Aux.Clear;
    Aux.Add('SELECT NFC_CFOP, COALESCE(CFO_NATUREZA, '''') CFO_NATUREZA, COALESCE(SUM(NFC_VALOR), 0) TOTAL');
    Aux.Add('FROM NFC');
    Aux.Add('LEFT JOIN CFOP ON NFC_CFOP = CFO_CFOP');
    Aux.Add('WHERE NFC_DATAC IS NULL AND NFC_SITUACAO_NFCE = ''AUTORIZADA''');
    Aux.Add('  AND NFC_DATA BETWEEN :DATA_INI AND :DATA_FIM');
    Aux.Add('GROUP BY NFC_CFOP, CFO_NATUREZA');
    Aux.AddParam('DATA_INI', FormatDateTime('dd.mm.yyyy', DataInicio));
    Aux.AddParam('DATA_FIM', FormatDateTime('dd.mm.yyyy', DataFim));
    Aux.Open;

    Aux.DataSet.First;
    while not Aux.DataSet.Eof do
    begin
      ItemObj := TJSONObject.Create;
      ItemObj.AddPair('cfop', Aux.DataSet.FieldByName('NFC_CFOP').AsString);
      ItemObj.AddPair('natureza', Aux.DataSet.FieldByName('CFO_NATUREZA').AsString);
      ItemObj.AddPair('total', TJSONNumber.Create(Aux.DataSet.FieldByName('TOTAL').AsCurrency));
      TotaisCfopArr.AddElement(ItemObj);
      Aux.DataSet.Next;
    end;

    Aux.Clear;
    Aux.Add('SELECT COALESCE(SUM(NFC_VALOR), 0) AS SOMA, COUNT(NFC_CODIGO) AS TOTAL');
    Aux.Add('FROM NFC');
    Aux.Add('WHERE NFC_DATAC IS NULL AND NFC_SITUACAO_NFCE = ''AUTORIZADA''');
    Aux.Add('  AND NFC_DATA BETWEEN :DATA_INI AND :DATA_FIM');
    Aux.AddParam('DATA_INI', FormatDateTime('dd.mm.yyyy', DataInicio));
    Aux.AddParam('DATA_FIM', FormatDateTime('dd.mm.yyyy', DataFim));
    Aux.Open;

    ResumoObj.AddPair('soma', TJSONNumber.Create(Aux.DataSet.FieldByName('SOMA').AsCurrency));
    ResumoObj.AddPair('total', TJSONNumber.Create(Aux.DataSet.FieldByName('TOTAL').AsInteger));

    PeriodoObj.AddPair('data_inicio', FormatDateTime('yyyy-mm-dd', DataInicio));
    PeriodoObj.AddPair('data_fim', FormatDateTime('yyyy-mm-dd', DataFim));

    TotaisObj.AddPair('nfces', NfceArr);
    TotaisObj.AddPair('cfop_totais', TotaisCfopArr);
    TotaisObj.AddPair('resumo', ResumoObj);

    DataObj.AddPair('periodo', PeriodoObj);
    DataObj.AddPair('dados', TotaisObj);

    Res.Status(THTTPStatus.OK)
      .Send<TJSONObject>(SuccessResponse(DataObj, 'Relatorio NFC-e emitidas carregado com sucesso.'));
  except
    on E: Exception do
      Res.Status(THTTPStatus.InternalServerError)
        .Send<TJSONObject>(ErrorResponse('Falha ao carregar relatorio NFC-e emitidas.', 'INTERNAL_ERROR', E.Message));
  end;
end;

class procedure TRelatoriosController.Resumo(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query: iQuery;
  DataInicio, DataFim: TDate;
  PDV: Integer;
  QuantidadeVendas: Integer;
  TotalVendas, TicketMedio, TotalCredito, TotalDebito, Saldo: Currency;
  DataObj, PeriodoObj, ResumoVendasObj, ResumoCaixaObj: TJSONObject;
  VendasPorDiaArr, TopProdutosArr: TJSONArray;
  Item: TJSONObject;
begin
  DataInicio := Date - 7;
  DataFim := Date;
  PDV := 0;

  if Req.Query.ContainsKey('dataInicio') and
     (not ParseDateParam(Req.Query.Items['dataInicio'], DataInicio)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro dataInicio invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  if Req.Query.ContainsKey('dataFim') and
     (not ParseDateParam(Req.Query.Items['dataFim'], DataFim)) then
  begin
    Res.Status(THTTPStatus.BadRequest)
      .Send<TJSONObject>(ErrorResponse('Parametro dataFim invalido.', 'VALIDATION_ERROR'));
    Exit;
  end;

  Query := TDatabase.Query;
  DataObj := TJSONObject.Create;
  PeriodoObj := TJSONObject.Create;
  ResumoVendasObj := TJSONObject.Create;
  ResumoCaixaObj := TJSONObject.Create;
  VendasPorDiaArr := TJSONArray.Create;
  TopProdutosArr := TJSONArray.Create;

  try
    Query.Clear;
    Query.Add('SELECT COUNT(V.VEN_CODIGO) QTD, COALESCE(SUM(V.VEN_VALOR), 0) TOTAL');
    Query.Add('FROM VENDAS V');
    Query.Add('WHERE (V.VEN_DATAC = ''01/01/1900'' OR V.VEN_DATAC IS NULL)');
    Query.Add('  AND V.VEN_DATA BETWEEN :DATA_INI AND :DATA_FIM');
    Query.AddParam('DATA_INI', FormatDateTime('dd.mm.yyyy', DataInicio));
    Query.AddParam('DATA_FIM', FormatDateTime('dd.mm.yyyy', DataFim));
    Query.Open;

    QuantidadeVendas := Query.DataSet.FieldByName('QTD').AsInteger;
    TotalVendas := Query.DataSet.FieldByName('TOTAL').AsCurrency;

    if QuantidadeVendas > 0 then
      TicketMedio := TotalVendas / QuantidadeVendas
    else
      TicketMedio := 0;

    Query.Clear;
    Query.Add('SELECT COALESCE(SUM(M.MOV_CREDITO), 0) TOTAL_CREDITO,');
    Query.Add('       COALESCE(SUM(M.MOV_DEBITO), 0) TOTAL_DEBITO');
    Query.Add('FROM MOVIMENTACOES M');
    Query.Add('WHERE M.MOV_CON = 0 AND M.MOV_DATA BETWEEN :DATA_INI AND :DATA_FIM');
    Query.AddParam('DATA_INI', FormatDateTime('dd.mm.yyyy', DataInicio));
    Query.AddParam('DATA_FIM', FormatDateTime('dd.mm.yyyy', DataFim));
    Query.Open;

    TotalCredito := Query.DataSet.FieldByName('TOTAL_CREDITO').AsCurrency;
    TotalDebito := Query.DataSet.FieldByName('TOTAL_DEBITO').AsCurrency;
    Saldo := TotalCredito - TotalDebito;

    Query.Clear;
    Query.Add('SELECT V.VEN_DATA, COUNT(V.VEN_CODIGO) QTD, COALESCE(SUM(V.VEN_VALOR), 0) TOTAL');
    Query.Add('FROM VENDAS V');
    Query.Add('WHERE (V.VEN_DATAC = ''01/01/1900'' OR V.VEN_DATAC IS NULL)');
    Query.Add('  AND V.VEN_DATA BETWEEN :DATA_INI AND :DATA_FIM');
    Query.Add('GROUP BY V.VEN_DATA');
    Query.Add('ORDER BY V.VEN_DATA');
    Query.AddParam('DATA_INI', FormatDateTime('dd.mm.yyyy', DataInicio));
    Query.AddParam('DATA_FIM', FormatDateTime('dd.mm.yyyy', DataFim));
    Query.Open;

    Query.DataSet.First;
    while not Query.DataSet.Eof do
    begin
      Item := TJSONObject.Create;
      Item.AddPair('data', FormatDateTime('yyyy-mm-dd', Query.DataSet.FieldByName('VEN_DATA').AsDateTime));
      Item.AddPair('quantidade', TJSONNumber.Create(Query.DataSet.FieldByName('QTD').AsInteger));
      Item.AddPair('total', TJSONNumber.Create(Query.DataSet.FieldByName('TOTAL').AsCurrency));
      VendasPorDiaArr.AddElement(Item);
      Query.DataSet.Next;
    end;

    Query.Clear;
    Query.Add('SELECT FIRST 5 P.PRO_CODIGO, P.PRO_NOME,');
    Query.Add('       COALESCE(SUM(VE.VE_QUANTIDADE), 0) QUANTIDADE,');
    Query.Add('       COALESCE(SUM(VE.VE_VALOR * VE.VE_QUANTIDADE), 0) TOTAL');
    Query.Add('FROM VEN_EST VE');
    Query.Add('JOIN VENDAS V ON V.VEN_CODIGO = VE.VE_VEN');
    Query.Add('JOIN PRODUTOS P ON P.PRO_CODIGO = VE.VE_PRO');
    Query.Add('WHERE (V.VEN_DATAC = ''01/01/1900'' OR V.VEN_DATAC IS NULL)');
    Query.Add('  AND V.VEN_DATA BETWEEN :DATA_INI AND :DATA_FIM');
    Query.Add('GROUP BY P.PRO_CODIGO, P.PRO_NOME');
    Query.Add('ORDER BY TOTAL DESC');
    Query.AddParam('DATA_INI', FormatDateTime('dd.mm.yyyy', DataInicio));
    Query.AddParam('DATA_FIM', FormatDateTime('dd.mm.yyyy', DataFim));
    Query.Open;

    Query.DataSet.First;
    while not Query.DataSet.Eof do
    begin
      Item := TJSONObject.Create;
      Item.AddPair('codigo', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_CODIGO').AsInteger));
      Item.AddPair('descricao', Query.DataSet.FieldByName('PRO_NOME').AsString);
      Item.AddPair('quantidade', TJSONNumber.Create(Query.DataSet.FieldByName('QUANTIDADE').AsFloat));
      Item.AddPair('total', TJSONNumber.Create(Query.DataSet.FieldByName('TOTAL').AsCurrency));
      TopProdutosArr.AddElement(Item);
      Query.DataSet.Next;
    end;

    PeriodoObj.AddPair('data_inicio', FormatDateTime('yyyy-mm-dd', DataInicio));
    PeriodoObj.AddPair('data_fim', FormatDateTime('yyyy-mm-dd', DataFim));
    PeriodoObj.AddPair('pdv', TJSONNumber.Create(PDV));

    ResumoVendasObj.AddPair('quantidade_vendas', TJSONNumber.Create(QuantidadeVendas));
    ResumoVendasObj.AddPair('total_vendas', TJSONNumber.Create(TotalVendas));
    ResumoVendasObj.AddPair('ticket_medio', TJSONNumber.Create(TicketMedio));

    ResumoCaixaObj.AddPair('total_credito', TJSONNumber.Create(TotalCredito));
    ResumoCaixaObj.AddPair('total_debito', TJSONNumber.Create(TotalDebito));
    ResumoCaixaObj.AddPair('saldo', TJSONNumber.Create(Saldo));

    DataObj.AddPair('periodo', PeriodoObj);
    DataObj.AddPair('resumo_vendas', ResumoVendasObj);
    DataObj.AddPair('resumo_caixa', ResumoCaixaObj);
    DataObj.AddPair('vendas_por_dia', VendasPorDiaArr);
    DataObj.AddPair('top_produtos', TopProdutosArr);

    Res.Status(THTTPStatus.OK)
      .Send<TJSONObject>(SuccessResponse(DataObj, 'Resumo de relatorios carregado com sucesso.'));
  except
    on E: Exception do
      Res.Status(THTTPStatus.InternalServerError)
        .Send<TJSONObject>(ErrorResponse('Falha ao carregar resumo de relatorios.', 'INTERNAL_ERROR', E.Message));
  end;
end;

class procedure TRelatoriosController.Registrar;
begin
  THorse.Get('/v1/relatorios/resumo', Resumo);
  THorse.Get('/v1/relatorios/vendas-analitico', VendasAnalitico);
  THorse.Get('/v1/relatorios/nfce-emitidas', NFCeEmitidas);

  // 9 Rotas de Vendas (Confecções / PDV Novo)
  THorse.Get('/v1/relatorios/vendas/diario', VendasDiario);
  THorse.Get('/v1/relatorios/vendas/analitico', VendasAnalitico);
  THorse.Get('/v1/relatorios/vendas/por-grupo', VendasPorGrupo);
  THorse.Get('/v1/relatorios/vendas/por-grupo-especifico', VendasPorGrupoEspecifico);
  THorse.Get('/v1/relatorios/vendas/por-produto', VendasPorProduto);
  THorse.Get('/v1/relatorios/vendas/por-cliente', VendasPorCliente);
  THorse.Get('/v1/relatorios/vendas/por-vendedor', VendasPorVendedor);
  THorse.Get('/v1/relatorios/vendas/comissao-vendedor', ComissaoVendedor);
  THorse.Get('/v1/relatorios/vendas/media-tickets', MediaTickets);
end;

initialization
  Swagger
    .Path('relatorios/resumo')
      .Tag('relatorios')
      .GET('Resumo de Relatorios', 'Retorna resumo consolidado de vendas e caixa por periodo e PDV')
        .AddParamQuery('dataInicio', 'Data inicial')
        	.Schema(SWAG_STRING).&End
        .AddParamQuery('dataFim', 'Data Final')
        	.Schema(SWAG_STRING).&End
        .AddResponse(200, 'Operacao bem sucedida').&End
        .AddResponse(400).&End
        .AddResponse(500).&End
      .&End
    .&End
    .Path('relatorios/vendas-analitico')
      .Tag('relatorios')
      .GET('Vendas Analitico', 'Retorna relatorio analitico de vendas por periodo')
        .AddParamQuery('dataInicio', 'Data inicial')
          .Schema(SWAG_STRING).&End
        .AddParamQuery('dataFim', 'Data Final')
          .Schema(SWAG_STRING).&End
        .AddResponse(200, 'Operacao bem sucedida').&End
        .AddResponse(400).&End
        .AddResponse(500).&End
      .&End
    .&End
    .Path('relatorios/vendas/diario')
      .Tag('relatorios')
      .GET('Vendas Diario', 'Retorna relatorio diario de vendas')
        .AddParamQuery('dataInicio', 'Data inicial').Schema(SWAG_STRING).&End
        .AddParamQuery('dataFim', 'Data final').Schema(SWAG_STRING).&End
        .AddResponse(200, 'Operacao bem sucedida').&End
      .&End
    .&End
    .Path('relatorios/vendas/por-grupo')
      .Tag('relatorios')
      .GET('Vendas por Grupo', 'Retorna relatorio de vendas agrupadas por grupo/subgrupo')
        .AddParamQuery('dataInicio', 'Data inicial').Schema(SWAG_STRING).&End
        .AddParamQuery('dataFim', 'Data final').Schema(SWAG_STRING).&End
        .AddResponse(200, 'Operacao bem sucedida').&End
      .&End
    .&End
    .Path('relatorios/vendas/por-grupo-especifico')
      .Tag('relatorios')
      .GET('Vendas Grupo Especifico', 'Retorna vendas detalhadas de produtos de um grupo')
        .AddParamQuery('dataInicio', 'Data inicial').Schema(SWAG_STRING).&End
        .AddParamQuery('dataFim', 'Data final').Schema(SWAG_STRING).&End
        .AddParamQuery('grupo', 'Codigo do Grupo').Schema(SWAG_INTEGER).&End
        .AddResponse(200, 'Operacao bem sucedida').&End
      .&End
    .&End
    .Path('relatorios/vendas/por-produto')
      .Tag('relatorios')
      .GET('Vendas por Produto', 'Extrato de vendas de um produto especifico')
        .AddParamQuery('dataInicio', 'Data inicial').Schema(SWAG_STRING).&End
        .AddParamQuery('dataFim', 'Data final').Schema(SWAG_STRING).&End
        .AddParamQuery('produto', 'Codigo do Produto').Schema(SWAG_INTEGER).&End
        .AddResponse(200, 'Operacao bem sucedida').&End
      .&End
    .&End
    .Path('relatorios/vendas/por-cliente')
      .Tag('relatorios')
      .GET('Vendas por Cliente', 'Extrato de compras de um cliente especifico')
        .AddParamQuery('dataInicio', 'Data inicial').Schema(SWAG_STRING).&End
        .AddParamQuery('dataFim', 'Data final').Schema(SWAG_STRING).&End
        .AddParamQuery('cliente', 'Codigo do Cliente').Schema(SWAG_INTEGER).&End
        .AddResponse(200, 'Operacao bem sucedida').&End
      .&End
    .&End
    .Path('relatorios/vendas/por-vendedor')
      .Tag('relatorios')
      .GET('Vendas por Vendedor', 'Relatorio de vendas por vendedor')
        .AddParamQuery('dataInicio', 'Data inicial').Schema(SWAG_STRING).&End
        .AddParamQuery('dataFim', 'Data final').Schema(SWAG_STRING).&End
        .AddParamQuery('vendedor', 'Codigo do Vendedor').Schema(SWAG_INTEGER).&End
        .AddResponse(200, 'Operacao bem sucedida').&End
      .&End
    .&End
    .Path('relatorios/vendas/comissao-vendedor')
      .Tag('relatorios')
      .GET('Comissao por Vendedor', 'Relatorio de comissao apurada por vendedor')
        .AddParamQuery('dataInicio', 'Data inicial').Schema(SWAG_STRING).&End
        .AddParamQuery('dataFim', 'Data final').Schema(SWAG_STRING).&End
        .AddParamQuery('vendedor', 'Codigo do Vendedor').Schema(SWAG_INTEGER).&End
        .AddResponse(200, 'Operacao bem sucedida').&End
      .&End
    .&End
    .Path('relatorios/vendas/media-tickets')
      .Tag('relatorios')
      .GET('Media por Tickets', 'Relatorio de ticket medio diário e geral')
        .AddParamQuery('dataInicio', 'Data inicial').Schema(SWAG_STRING).&End
        .AddParamQuery('dataFim', 'Data final').Schema(SWAG_STRING).&End
        .AddResponse(200, 'Operacao bem sucedida').&End
      .&End
    .&End
    .Path('relatorios/nfce-emitidas')
      .Tag('relatorios')
      .GET('NFC-e Emitidas', 'Retorna relatorio de NFC-e emitidas por periodo')
        .AddParamQuery('dataInicio', 'Data inicial')
          .Schema(SWAG_STRING).&End
        .AddParamQuery('dataFim', 'Data final')
          .Schema(SWAG_STRING).&End
      .&End
    .&End;

end.
