unit Dashboard.Controller;

interface

uses
  Horse,
  Horse.Commons,
  Horse.GBSwagger,
  System.SysUtils,
  System.JSON,
  System.DateUtils,
  UnitConnection.Model.Interfaces;

type
  TDashboardController = class
  private
    class function ParseDateParam(const AValue: string; out ADate: TDate): Boolean; static;
    class function SuccessResponse(AData: TJSONValue; const AMessage: string = ''): TJSONObject; static;
    class function ErrorResponse(const AMessage, ACode: string; const ADetails: string = ''): TJSONObject; static;
  public
    class procedure Registrar;
    class procedure Estatisticas(Req: THorseRequest; Res: THorseResponse; Next: TProc);
  end;

implementation

uses
  UnitDatabase,
  UnitFunctions;

class function TDashboardController.ParseDateParam(const AValue: string; out ADate: TDate): Boolean;
var
  DateTimeValue: TDateTime;
  FS: TFormatSettings;
begin
  if Trim(AValue).IsEmpty then
    Exit(False);

  if TryISO8601ToDate(AValue, DateTimeValue, False) then
  begin
    ADate := DateOf(DateTimeValue);
    Exit(True);
  end;

  FS := TFormatSettings.Create;
  FS.DateSeparator := '/';
  FS.ShortDateFormat := 'dd/mm/yyyy';

  Result := TryStrToDate(AValue, DateTimeValue, FS);
  if Result then
    ADate := DateOf(DateTimeValue);
end;

class function TDashboardController.SuccessResponse(AData: TJSONValue; const AMessage: string): TJSONObject;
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

class function TDashboardController.ErrorResponse(const AMessage, ACode, ADetails: string): TJSONObject;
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

class procedure TDashboardController.Estatisticas(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query: iQuery;
  DataInicio, DataFim: TDate;
  DataObj, ItemObj: TJSONObject;
  VendasDiariasArr, TopProdutosArr: TJSONArray;
  TotalFaturado, TicketMedio, MaiorVendaValor, MaiorLucroVenda: Double;
  QtdVendasTotal: Integer;
  DataIniStr, DataFimStr: string;
begin
  DataInicio := Date - 30;
  DataFim := Date;

  if Req.Query.ContainsKey('dataInicio') then
  begin
    if not ParseDateParam(Req.Query.Items['dataInicio'], DataInicio) then
    begin
      Res.Status(THTTPStatus.BadRequest)
        .Send<TJSONObject>(ErrorResponse('Parametro dataInicio invalido. Use yyyy-mm-dd ou dd/mm/yyyy.', 'VALIDATION_ERROR'));
      Exit;
    end;
  end
  else if Req.Query.ContainsKey('data_inicio') then
  begin
    if not ParseDateParam(Req.Query.Items['data_inicio'], DataInicio) then
    begin
      Res.Status(THTTPStatus.BadRequest)
        .Send<TJSONObject>(ErrorResponse('Parametro data_inicio invalido. Use yyyy-mm-dd ou dd/mm/yyyy.', 'VALIDATION_ERROR'));
      Exit;
    end;
  end;

  if Req.Query.ContainsKey('dataFim') then
  begin
    if not ParseDateParam(Req.Query.Items['dataFim'], DataFim) then
    begin
      Res.Status(THTTPStatus.BadRequest)
        .Send<TJSONObject>(ErrorResponse('Parametro dataFim invalido. Use yyyy-mm-dd ou dd/mm/yyyy.', 'VALIDATION_ERROR'));
      Exit;
    end;
  end
  else if Req.Query.ContainsKey('data_fim') then
  begin
    if not ParseDateParam(Req.Query.Items['data_fim'], DataFim) then
    begin
      Res.Status(THTTPStatus.BadRequest)
        .Send<TJSONObject>(ErrorResponse('Parametro data_fim invalido. Use yyyy-mm-dd ou dd/mm/yyyy.', 'VALIDATION_ERROR'));
      Exit;
    end;
  end;

  DataIniStr := FormatDateTime('dd.mm.yyyy', DataInicio);
  DataFimStr := FormatDateTime('dd.mm.yyyy', DataFim);

  Query := TDatabase.Query;
  DataObj := TJSONObject.Create;
  VendasDiariasArr := TJSONArray.Create;
  TopProdutosArr := TJSONArray.Create;

  try
    // 1. Total faturado, qtd vendas, maior venda
    Query.Clear;
    Query.Add('SELECT COALESCE(SUM(V.VEN_VALOR), 0) AS TOTAL_FATURADO,');
    Query.Add('       COUNT(DISTINCT V.VEN_CODIGO) AS QTD_VENDAS,');
    Query.Add('       COALESCE(MAX(V.VEN_VALOR), 0) AS MAIOR_VENDA');
    Query.Add('FROM VENDAS V');
    Query.Add('WHERE V.VEN_DATA BETWEEN :DATA_INI AND :DATA_FIM');
    Query.Add('  AND (V.VEN_DATAC IS NULL OR V.VEN_DATAC = ''01/01/1900'')');
    Query.AddParam('DATA_INI', DataIniStr);
    Query.AddParam('DATA_FIM', DataFimStr);
    Query.Open;

    TotalFaturado := Query.DataSet.FieldByName('TOTAL_FATURADO').AsCurrency;
    QtdVendasTotal := Query.DataSet.FieldByName('QTD_VENDAS').AsInteger;
    MaiorVendaValor := Query.DataSet.FieldByName('MAIOR_VENDA').AsCurrency;

    if QtdVendasTotal > 0 then
      TicketMedio := TotalFaturado / QtdVendasTotal
    else
      TicketMedio := 0.0;

    // 2. Maior lucro por venda
    Query.Clear;
    Query.Add('SELECT FIRST 1 COALESCE(SUM(VE.VE_LUCRO), 0) AS LUCRO');
    Query.Add('FROM VENDAS V');
    Query.Add('JOIN VEN_EST VE ON VE.VE_VEN = V.VEN_CODIGO');
    Query.Add('WHERE V.VEN_DATA BETWEEN :DATA_INI AND :DATA_FIM');
    Query.Add('  AND (V.VEN_DATAC IS NULL OR V.VEN_DATAC = ''01/01/1900'')');
    Query.Add('GROUP BY V.VEN_CODIGO');
    Query.Add('ORDER BY LUCRO DESC');
    Query.AddParam('DATA_INI', DataIniStr);
    Query.AddParam('DATA_FIM', DataFimStr);
    Query.Open;

    if not Query.DataSet.IsEmpty then
      MaiorLucroVenda := Query.DataSet.FieldByName('LUCRO').AsCurrency
    else
      MaiorLucroVenda := 0.0;

    // 3. Vendas diarias
    Query.Clear;
    Query.Add('SELECT V.VEN_DATA, COUNT(DISTINCT V.VEN_CODIGO) AS QTD_VENDAS,');
    Query.Add('       COALESCE(SUM(V.VEN_VALOR), 0) AS VALOR_TOTAL');
    Query.Add('FROM VENDAS V');
    Query.Add('WHERE V.VEN_DATA BETWEEN :DATA_INI AND :DATA_FIM');
    Query.Add('  AND (V.VEN_DATAC IS NULL OR V.VEN_DATAC = ''01/01/1900'')');
    Query.Add('GROUP BY V.VEN_DATA');
    Query.Add('ORDER BY V.VEN_DATA ASC');
    Query.AddParam('DATA_INI', DataIniStr);
    Query.AddParam('DATA_FIM', DataFimStr);
    Query.Open;

    Query.DataSet.First;
    while not Query.DataSet.Eof do
    begin
      ItemObj := TJSONObject.Create;
      ItemObj.AddPair('data', FormatDateTime('yyyy-mm-dd', Query.DataSet.FieldByName('VEN_DATA').AsDateTime));
      ItemObj.AddPair('valorTotal', TJSONNumber.Create(Query.DataSet.FieldByName('VALOR_TOTAL').AsCurrency));
      ItemObj.AddPair('valor', TJSONNumber.Create(Query.DataSet.FieldByName('VALOR_TOTAL').AsCurrency));
      ItemObj.AddPair('total', TJSONNumber.Create(Query.DataSet.FieldByName('VALOR_TOTAL').AsCurrency));
      ItemObj.AddPair('qtdVendas', TJSONNumber.Create(Query.DataSet.FieldByName('QTD_VENDAS').AsInteger));
      ItemObj.AddPair('quantidade', TJSONNumber.Create(Query.DataSet.FieldByName('QTD_VENDAS').AsInteger));
      VendasDiariasArr.AddElement(ItemObj);
      Query.DataSet.Next;
    end;

    // 4. Produtos mais vendidos
    Query.Clear;
    Query.Add('SELECT FIRST 10 P.PRO_CODIGO, P.PRO_NOME,');
    Query.Add('       COALESCE(SUM(VE.VE_QUANTIDADE), 0) AS QUANTIDADE,');
    Query.Add('       COALESCE(SUM(VE.VE_VALOR * VE.VE_QUANTIDADE), 0) AS TOTAL_VALOR');
    Query.Add('FROM VEN_EST VE');
    Query.Add('JOIN VENDAS V ON V.VEN_CODIGO = VE.VE_VEN');
    Query.Add('JOIN PRODUTOS P ON P.PRO_CODIGO = VE.VE_PRO');
    Query.Add('WHERE V.VEN_DATA BETWEEN :DATA_INI AND :DATA_FIM');
    Query.Add('  AND (V.VEN_DATAC IS NULL OR V.VEN_DATAC = ''01/01/1900'')');
    Query.Add('GROUP BY P.PRO_CODIGO, P.PRO_NOME');
    Query.Add('ORDER BY QUANTIDADE DESC, TOTAL_VALOR DESC');
    Query.AddParam('DATA_INI', DataIniStr);
    Query.AddParam('DATA_FIM', DataFimStr);
    Query.Open;

    Query.DataSet.First;
    while not Query.DataSet.Eof do
    begin
      ItemObj := TJSONObject.Create;
      ItemObj.AddPair('codigo', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_CODIGO').AsInteger));
      ItemObj.AddPair('descricao', Query.DataSet.FieldByName('PRO_NOME').AsString);
      ItemObj.AddPair('nome', Query.DataSet.FieldByName('PRO_NOME').AsString);
      ItemObj.AddPair('quantidade', TJSONNumber.Create(Query.DataSet.FieldByName('QUANTIDADE').AsFloat));
      ItemObj.AddPair('totalValor', TJSONNumber.Create(Query.DataSet.FieldByName('TOTAL_VALOR').AsCurrency));
      ItemObj.AddPair('total', TJSONNumber.Create(Query.DataSet.FieldByName('TOTAL_VALOR').AsCurrency));
      TopProdutosArr.AddElement(ItemObj);
      Query.DataSet.Next;
    end;

    DataObj.AddPair('totalFaturado', TJSONNumber.Create(TotalFaturado));
    DataObj.AddPair('ticketMedio', TJSONNumber.Create(TicketMedio));
    DataObj.AddPair('maiorVendaValor', TJSONNumber.Create(MaiorVendaValor));
    DataObj.AddPair('maiorVenda', TJSONNumber.Create(MaiorVendaValor));
    DataObj.AddPair('maiorLucroVenda', TJSONNumber.Create(MaiorLucroVenda));
    DataObj.AddPair('vendasDiarias', VendasDiariasArr);
    DataObj.AddPair('produtosMaisVendidos', TopProdutosArr);
    DataObj.AddPair('topProdutos', TopProdutosArr.Clone as TJSONArray);

    Res.Status(THTTPStatus.OK).Send<TJSONObject>(SuccessResponse(DataObj, 'Estatisticas do dashboard carregadas com sucesso.'));
  except
    on E: Exception do
      Res.Status(THTTPStatus.InternalServerError)
        .Send<TJSONObject>(ErrorResponse('Falha ao obter estatisticas do dashboard.', 'INTERNAL_ERROR', E.Message));
  end;
end;

class procedure TDashboardController.Registrar;
begin
  THorse.Get('/dashboard/estatisticas', Estatisticas);
  THorse.Get('/v1/dashboard/estatisticas', Estatisticas);
end;

initialization
  Swagger
    .Path('dashboard/estatisticas')
      .Tag('Dashboard')
      .GET('Obter Estatisticas do Dashboard', 'Retorna vendas diarias, produtos mais vendidos e totais financeiros do periodo')
        .AddResponse(200, 'Operacao bem sucedida').&End
        .AddResponse(400, 'Requisicao invalida').&End
        .AddResponse(500, 'Erro interno').&End
      .&End
    .&End;

end.
