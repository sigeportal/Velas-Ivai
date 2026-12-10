unit Davs.Controller;

interface

uses
  Horse,
  Horse.Commons,
  System.JSON, UnitConnection.Model.Interfaces;

type
  TDavsController = class
  public
    class procedure Registrar;
    class procedure ListarPendentes(Req: THorseRequest; Res: THorseResponse);
    class procedure BuscarDAV(Req: THorseRequest; Res: THorseResponse);
    class procedure AtualizarCorrecoes(Req: THorseRequest; Res: THorseResponse);
    class procedure MarcarEmitido(Req: THorseRequest; Res: THorseResponse);
  end;

implementation

uses
  SysUtils,
  UnitDatabase;

function CampoTexto(Obj: TJSONObject; const Nome: string): string;
begin
  Result := '';
  if Assigned(Obj) then
    Obj.TryGetValue<string>(Nome, Result);
end;

function CampoInteiro(Obj: TJSONObject; const Nome: string; Padrao: Integer = 0): Integer;
begin
  Result := Padrao;
  if Assigned(Obj) then
    Obj.TryGetValue<Integer>(Nome, Result);
end;

function CampoFloat(Obj: TJSONObject; const Nome: string; Padrao: Double = 0): Double;
begin
  Result := Padrao;
  if Assigned(Obj) then
    Obj.TryGetValue<Double>(Nome, Result);
end;

function ItemInvalido(Query: iQuery): Boolean;
begin
  Result :=
    Query.DataSet.FieldByName('PRO_NCM').AsString.Trim.IsEmpty or
    Query.DataSet.FieldByName('EMBALAGEM').AsString.Trim.IsEmpty or
    Query.DataSet.FieldByName('CST_ICMS').AsString.Trim.IsEmpty;
end;

procedure AddItemDAV(Itens: TJSONArray; Query: iQuery);
var
  Obj: TJSONObject;
  Quantidade: Double;
  ValorTotal: Currency;
begin
  Quantidade := Query.DataSet.FieldByName('DP_QUANTIDADE').AsFloat;
  ValorTotal := Query.DataSet.FieldByName('DP_VALOR').AsCurrency;

  Obj := TJSONObject.Create;
  Obj.AddPair('codigo', TJSONNumber.Create(Query.DataSet.FieldByName('DP_CODIGO').AsInteger));
  Obj.AddPair('produto', TJSONNumber.Create(Query.DataSet.FieldByName('DP_PRO').AsInteger));
  Obj.AddPair('nome', Query.DataSet.FieldByName('PRO_NOME').AsString);
  Obj.AddPair('descricao', Query.DataSet.FieldByName('PRO_DESCRICAO').AsString);
  Obj.AddPair('quantidade', TJSONNumber.Create(Quantidade));
  Obj.AddPair('valorUnitario', TJSONNumber.Create(Query.DataSet.FieldByName('VALORUNIT').AsCurrency));
  Obj.AddPair('valorTotal', TJSONNumber.Create(ValorTotal));
  Obj.AddPair('ncm', Query.DataSet.FieldByName('PRO_NCM').AsString);
  Obj.AddPair('cest', Query.DataSet.FieldByName('PRO_CEST').AsString);
  Obj.AddPair('cfop', Query.DataSet.FieldByName('PRO_CFOP').AsString);
  Obj.AddPair('cstIcms', Query.DataSet.FieldByName('CST_ICMS').AsString);
  Obj.AddPair('aliqIcms', TJSONNumber.Create(Query.DataSet.FieldByName('TOT_ALIQUOTA').AsFloat));
  Obj.AddPair('embalagem', Query.DataSet.FieldByName('EMBALAGEM').AsString);
  Obj.AddPair('gtin', Query.DataSet.FieldByName('PRO_GTIN').AsString);
  Obj.AddPair('invalido', TJSONBool.Create(ItemInvalido(Query)));
  Itens.AddElement(Obj);
end;

class procedure TDavsController.ListarPendentes(Req: THorseRequest; Res: THorseResponse);
var
  Query: iQuery;
  Lista: TJSONArray;
  Obj: TJSONObject;
  Pagina, Limite, Pular: Integer;
begin
  Pagina := 1;
  Limite := 100;
  if Req.Query.ContainsKey('page') then
    Pagina := Req.Query.Items['page'].ToInteger;
  if Req.Query.ContainsKey('limit') then
    Limite := Req.Query.Items['limit'].ToInteger;
  if Pagina < 1 then Pagina := 1;
  if Limite < 1 then Limite := 100;
  Pular := (Pagina - 1) * Limite;

  Lista := TJSONArray.Create;
  Query := TDatabase.QueryFiscal;
  Query.Clear;
  Query.Add(Format('SELECT FIRST %d SKIP %d D.DAV_CODIGO, D.DAV_DATA, D.DAV_HORA, D.DAV_VALOR, D.DAV_VALOR_FISCAL, D.DAV_VENDA, D.DAV_FATURA,', [Limite, Pular]));
  Query.Add('       D.DAV_CPF_CNPJ, D.DAV_ESTADO, C.CLI_CODIGO, C.CLI_NOME,');
  Query.Add('       (SELECT COALESCE(COUNT(*), 0) FROM DAV_PRO DP WHERE DP.DP_DAV = D.DAV_CODIGO) AS ITENS');
  Query.Add('FROM DAV D');
  Query.Add('JOIN CLIENTES C ON D.DAV_CLI = C.CLI_CODIGO');
  Query.Add('WHERE D.DAV_ESTADO <> 3 AND D.DAV_DATA >= (CURRENT_DATE - 60)');
  Query.Add('ORDER BY D.DAV_CODIGO DESC');
  Query.Open;

  while not Query.DataSet.Eof do
  begin
    Obj := TJSONObject.Create;
    Obj.AddPair('codigo', TJSONNumber.Create(Query.DataSet.FieldByName('DAV_CODIGO').AsInteger));
    Obj.AddPair('data', FormatDateTime('yyyy-mm-dd', Query.DataSet.FieldByName('DAV_DATA').AsDateTime));
    Obj.AddPair('clienteCodigo', TJSONNumber.Create(Query.DataSet.FieldByName('CLI_CODIGO').AsInteger));
    Obj.AddPair('cliente', Query.DataSet.FieldByName('CLI_NOME').AsString);
    Obj.AddPair('cpfCnpj', Query.DataSet.FieldByName('DAV_CPF_CNPJ').AsString);
    Obj.AddPair('valor', TJSONNumber.Create(Query.DataSet.FieldByName('DAV_VALOR').AsCurrency));
    Obj.AddPair('valorFiscal', TJSONNumber.Create(Query.DataSet.FieldByName('DAV_VALOR_FISCAL').AsCurrency));
    Obj.AddPair('venda', TJSONNumber.Create(Query.DataSet.FieldByName('DAV_VENDA').AsInteger));
    Obj.AddPair('fatura', TJSONNumber.Create(Query.DataSet.FieldByName('DAV_FATURA').AsInteger));
    Obj.AddPair('estado', TJSONNumber.Create(Query.DataSet.FieldByName('DAV_ESTADO').AsInteger));
    Obj.AddPair('itensQuantidade', TJSONNumber.Create(Query.DataSet.FieldByName('ITENS').AsInteger));
    Lista.AddElement(Obj);
    Query.DataSet.Next;
  end;

  Res.Send<TJSONArray>(Lista).Status(THTTPStatus.OK);
end;

class procedure TDavsController.BuscarDAV(Req: THorseRequest; Res: THorseResponse);
var
  Query, ItensQuery: iQuery;
  DAV: TJSONObject;
  Itens: TJSONArray;
  Codigo: Integer;
  TemInvalidos: Boolean;
begin
  Codigo := Req.Params.Items['id'].ToInteger;
  Query := TDatabase.QueryFiscal;
  Query.Clear;
  Query.Add('SELECT D.DAV_CODIGO, D.DAV_DATA, D.DAV_VALOR, D.DAV_VALOR_FISCAL, D.DAV_VENDA, D.DAV_FATURA,');
  Query.Add('       D.DAV_CPF_CNPJ, D.DAV_ESTADO, C.CLI_CODIGO, C.CLI_NOME');
  Query.Add('FROM DAV D JOIN CLIENTES C ON D.DAV_CLI = C.CLI_CODIGO');
  Query.Add('WHERE D.DAV_CODIGO = :CODIGO AND D.DAV_ESTADO <> 3');
  Query.AddParam('CODIGO', Codigo);
  Query.Open;

  if Query.DataSet.IsEmpty then
  begin
    Res.Status(THTTPStatus.NotFound).Send<TJSONObject>(
      TJSONObject.Create.AddPair('error', 'DAV pendente não encontrado.'));
    Exit;
  end;

  DAV := TJSONObject.Create;
  DAV.AddPair('codigo', TJSONNumber.Create(Query.DataSet.FieldByName('DAV_CODIGO').AsInteger));
  DAV.AddPair('data', FormatDateTime('yyyy-mm-dd', Query.DataSet.FieldByName('DAV_DATA').AsDateTime));
  DAV.AddPair('clienteCodigo', TJSONNumber.Create(Query.DataSet.FieldByName('CLI_CODIGO').AsInteger));
  DAV.AddPair('cliente', Query.DataSet.FieldByName('CLI_NOME').AsString);
  DAV.AddPair('cpfCnpj', Query.DataSet.FieldByName('DAV_CPF_CNPJ').AsString);
  DAV.AddPair('valor', TJSONNumber.Create(Query.DataSet.FieldByName('DAV_VALOR').AsCurrency));
  DAV.AddPair('valorFiscal', TJSONNumber.Create(Query.DataSet.FieldByName('DAV_VALOR_FISCAL').AsCurrency));
  DAV.AddPair('venda', TJSONNumber.Create(Query.DataSet.FieldByName('DAV_VENDA').AsInteger));
  DAV.AddPair('fatura', TJSONNumber.Create(Query.DataSet.FieldByName('DAV_FATURA').AsInteger));
  DAV.AddPair('estado', TJSONNumber.Create(Query.DataSet.FieldByName('DAV_ESTADO').AsInteger));

  Itens := TJSONArray.Create;
  TemInvalidos := False;
  ItensQuery := TDatabase.QueryFiscal;
  ItensQuery.Clear;
  ItensQuery.Add('SELECT TOT.TOT_ALIQUOTA, DP.DP_CODIGO, DP.DP_PRO, DP.DP_QUANTIDADE, DP.DP_VALOR, DP.DP_VALOR_FISCAL,');
  ItensQuery.Add('       (DP.DP_VALOR / DP.DP_QUANTIDADE) AS VALORUNIT,');
  ItensQuery.Add('       CASE WHEN COALESCE(DP.DP_NOME, '''') = '''' THEN P.PRO_NOME ELSE DP.DP_NOME END PRO_NOME,');
  ItensQuery.Add('       P.PRO_NCM, P.PRO_CEST, P.PRO_CFOP,');
  ItensQuery.Add('       CASE WHEN COALESCE(P.PRO_CST, '''') <> '''' THEN P.PRO_CST ELSE COALESCE(TOT.TOT_CST, '''') END CST_ICMS,');
  ItensQuery.Add('       CASE WHEN COALESCE(DP.DP_EMBALAGEM, '''') = '''' THEN COALESCE(UM.UM_UNIDADE, ''UN'') ELSE DP.DP_EMBALAGEM END EMBALAGEM,');
  ItensQuery.Add('       CASE WHEN COALESCE(DP.DP_GTIN, '''') = '''' THEN P.PRO_GTIN ELSE DP.DP_GTIN END PRO_GTIN,');
  ItensQuery.Add('       CAST(P.PRO_DESCRICAO AS VARCHAR(30)) PRO_DESCRICAO');
  ItensQuery.Add('FROM DAV_PRO DP');
  ItensQuery.Add('INNER JOIN PRODUTOS P ON DP.DP_PRO = P.PRO_CODIGO');
  ItensQuery.Add('LEFT JOIN UNIDADE_MED UM ON P.PRO_UM = UM.UM_CODIGO');
  ItensQuery.Add('LEFT JOIN TOTALIZADORES TOT ON P.PRO_TOTALIZADOR = TOT.TOT_CODIGO');
  ItensQuery.Add('WHERE DP.DP_DAV = :CODIGO');
  ItensQuery.Add('ORDER BY DP.DP_CODIGO');
  ItensQuery.AddParam('CODIGO', Codigo);
  ItensQuery.Open;

  while not ItensQuery.DataSet.Eof do
  begin
    TemInvalidos := TemInvalidos or ItemInvalido(ItensQuery);
    AddItemDAV(Itens, ItensQuery);
    ItensQuery.DataSet.Next;
  end;

  DAV.AddPair('temInvalidos', TJSONBool.Create(TemInvalidos));
  DAV.AddPair('itens', Itens);
  Res.Send<TJSONObject>(DAV).Status(THTTPStatus.OK);
end;

class procedure TDavsController.AtualizarCorrecoes(Req: THorseRequest; Res: THorseResponse);
var
  Query: iQuery;
  Body, Item: TJSONObject;
  ItensValue: TJSONValue;
  Itens: TJSONArray;
  Codigo, i, CodItem, CodProduto: Integer;
  Quantidade, ValorUnitario, ValorTotal, TotalDav: Double;
begin
  Codigo := Req.Params.Items['id'].ToInteger;
  if Req.Body.Trim.IsEmpty then
    raise Exception.Create('Dados de correção não informados.');

  Body := TJSONObject.ParseJSONValue(Req.Body) as TJSONObject;
  if not Assigned(Body) then
    raise Exception.Create('JSON inválido para correção do DAV.');

  try
    ItensValue := Body.GetValue('itens');
    if not (ItensValue is TJSONArray) then
      raise Exception.Create('Itens do DAV não informados.');

    Itens := TJSONArray(ItensValue);
    TotalDav := 0;
    Query := TDatabase.QueryFiscal;

    for i := 0 to Itens.Count - 1 do
    begin
      Item := Itens.Items[i] as TJSONObject;
      CodItem := CampoInteiro(Item, 'codigo');
      CodProduto := CampoInteiro(Item, 'produto');
      Quantidade := CampoFloat(Item, 'quantidade', 1);
      ValorUnitario := CampoFloat(Item, 'valorUnitario', 0);
      ValorTotal := Quantidade * ValorUnitario;
      TotalDav := TotalDav + ValorTotal;

      Query.Clear;
      Query.Add('UPDATE DAV_PRO SET DP_QUANTIDADE = :QUANTIDADE, DP_VALOR = :VALOR,');
      Query.Add('DP_NOME = :NOME, DP_GTIN = :GTIN, DP_EMBALAGEM = :EMBALAGEM');
      Query.Add('WHERE DP_CODIGO = :CODIGO AND DP_DAV = :DAV');
      Query.AddParam('QUANTIDADE', Quantidade);
      Query.AddParam('VALOR', ValorTotal);
      Query.AddParam('NOME', Copy(CampoTexto(Item, 'nome'), 1, 100));
      Query.AddParam('GTIN', Copy(CampoTexto(Item, 'gtin'), 1, 14));
      Query.AddParam('EMBALAGEM', Copy(CampoTexto(Item, 'embalagem'), 1, 10));
      Query.AddParam('CODIGO', CodItem);
      Query.AddParam('DAV', Codigo);
      Query.ExecSQL;

      Query.Clear;
      Query.Add('UPDATE PRODUTOS SET PRO_NCM = :NCM, PRO_CEST = :CEST, PRO_CFOP = :CFOP,');
      Query.Add('PRO_CST = :CST, PRO_GTIN = :GTIN, PRO_EMBALAGEM = :EMBALAGEM');
      Query.Add('WHERE PRO_CODIGO = :PRODUTO');
      Query.AddParam('NCM', Copy(CampoTexto(Item, 'ncm'), 1, 10));
      Query.AddParam('CEST', Copy(CampoTexto(Item, 'cest'), 1, 10));
      Query.AddParam('CFOP', Copy(CampoTexto(Item, 'cfop'), 1, 5));
      Query.AddParam('CST', Copy(CampoTexto(Item, 'cstIcms'), 1, 3));
      Query.AddParam('GTIN', Copy(CampoTexto(Item, 'gtin'), 1, 14));
      Query.AddParam('EMBALAGEM', Copy(CampoTexto(Item, 'embalagem'), 1, 10));
      Query.AddParam('PRODUTO', CodProduto);
      Query.ExecSQL;
    end;

    Query.Clear;
    Query.Add('UPDATE DAV SET DAV_CPF_CNPJ = :CPF, DAV_VALOR = :VALOR WHERE DAV_CODIGO = :CODIGO');
    Query.AddParam('CPF', Copy(CampoTexto(Body, 'cpfCnpj'), 1, 18));
    Query.AddParam('VALOR', TotalDav);
    Query.AddParam('CODIGO', Codigo);
    Query.ExecSQL;

    Res.Send<TJSONObject>(
      TJSONObject.Create
        .AddPair('codigo', TJSONNumber.Create(Codigo))
        .AddPair('valor', TJSONNumber.Create(TotalDav))
        .AddPair('message', 'Correções do DAV salvas.')
    ).Status(THTTPStatus.OK);
  finally
    Body.Free;
  end;
end;

class procedure TDavsController.MarcarEmitido(Req: THorseRequest; Res: THorseResponse);
var
  Query: iQuery;
  Body: TJSONObject;
  Codigo: Integer;
begin
  Codigo := Req.Params.Items['id'].ToInteger;
  Body := nil;
  if not Req.Body.Trim.IsEmpty then
    Body := TJSONObject.ParseJSONValue(Req.Body) as TJSONObject;
  try
    Query := TDatabase.QueryFiscal;
    Query.Clear;
    Query.Add('UPDATE DAV SET DAV_ESTADO = 3 WHERE DAV_CODIGO = :CODIGO');
    Query.AddParam('CODIGO', Codigo);
    Query.ExecSQL;

    Res.Send<TJSONObject>(
      TJSONObject.Create
        .AddPair('codigo', TJSONNumber.Create(Codigo))
        .AddPair('chave', CampoTexto(Body, 'chave'))
        .AddPair('message', 'DAV marcado como emitido.')
    ).Status(THTTPStatus.OK);
  finally
    if Assigned(Body) then
      Body.Free;
  end;
end;

class procedure TDavsController.Registrar;
begin
  THorse.Get('/v1/davs/pendentes', ListarPendentes);
  THorse.Get('/v1/davs/pendentes/:id', BuscarDAV);
  THorse.Put('/v1/davs/pendentes/:id', AtualizarCorrecoes);
  THorse.Post('/v1/davs/pendentes/:id/emitido', MarcarEmitido);
end;

end.
