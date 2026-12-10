unit UnitVendas.Controller;

interface
uses
  Horse,
  Horse.Commons,
  Horse.GBSwagger,
  Classes,
  SysUtils,
  System.Json, UnitVenEst.Model, UnitOperacoes.Strategy.Interfaces,
  FireDAC.Comp.Client,
  UnitOperacao.Venda;

type
  TVendasController = class
    class procedure Router;
    class procedure Get(Req: THorseRequest; Res: THorseResponse);
    class procedure GetForID(Req: THorseRequest; Res: THorseResponse);
    class procedure ListarVendasSalvas(Req: THorseRequest; Res: THorseResponse);
    class procedure SalvarVendaPendente(Req: THorseRequest; Res: THorseResponse);
    class procedure BuscarVendaSalva(Req: THorseRequest; Res: THorseResponse);
    class procedure ExcluirVendaSalva(Req: THorseRequest; Res: THorseResponse);
    class procedure Post(Req: THorseRequest; Res: THorseResponse);
    class procedure Put(Req: THorseRequest; Res: THorseResponse);
    class procedure Delete(Req: THorseRequest; Res: THorseResponse);
  end;

implementation

{ TVendasController }

uses
  UnitConnection.Model.Interfaces,
  UnitDatabase,
  UnitFunctions,
  UnitVendas.Model,
  UnitConstants,
  UnitTabela.Helpers, System.Generics.Collections, UnitPedFat.Model;

var
  VendaPostLock: TObject;

function JsonInt(AJson: TJSONObject; const AName: string; ADefault: Integer): Integer;
begin
  Result := ADefault;
  if Assigned(AJson) then
    AJson.TryGetValue<Integer>(AName, Result);
end;

function JsonFloat(AJson: TJSONObject; const AName: string; ADefault: Double): Double;
begin
  Result := ADefault;
  if Assigned(AJson) then
    AJson.TryGetValue<Double>(AName, Result);
end;

function JsonString(AJson: TJSONObject; const AName, ADefault: string): string;
begin
  Result := ADefault;
  if Assigned(AJson) then
    AJson.TryGetValue<string>(AName, Result);
end;
class procedure TVendasController.Delete(Req: THorseRequest; Res: THorseResponse);
var Vendas: TVendas;
  id: Integer;
begin
  try
    id := Req.Params.Items['id'].ToInteger();
    Vendas := TVendas.Create(TDatabase.Connection);
    Vendas.Apagar(id);
    Res.Send('').Status(THTTPStatus.NoContent);
  finally
    Vendas.DisposeOf;
  end;
end;

class procedure TVendasController.Get(Req: THorseRequest; Res: THorseResponse);
var
  Vendas: TVendas;
  aJson: TJSONArray;
  Query: iQuery;
  Filtros: TStringList;
  ParamName, ParamValue, QueryParams: string;
  i: Integer;
  Total: Integer;
  SQLBase: string;
  WhereClause: string;
begin
  aJson := TJSONArray.Create;
  Query := TDatabase.Query;
  Vendas := TVendas.Create(TDatabase.Connection);
  Vendas.CriaTabela;
  Filtros := TStringList.Create;
  try
    // Monta SELECT com ou sem limite
    if Req.Query.ContainsKey('total') then
    begin
      Total := Req.Query.Items['total'].ToInteger();
      if Total > 0 then
        SQLBase := Format('SELECT FIRST %d DISTINCT VEN_CODIGO FROM VENDAS', [Total])
      else
        SQLBase := 'SELECT DISTINCT VEN_CODIGO FROM VENDAS';
    end
    else
      SQLBase := 'SELECT DISTINCT VEN_CODIGO FROM VENDAS';

    // Monta filtros dinâmicos
    for QueryParams in Req.Query.Dictionary.Keys do
    begin
    	ParamName := QueryParams.ToUpper;
      ParamValue := Req.Query.Items[ParamName].Replace('''', '');

      // Ignora parâmetros de controle como "total"
      if ParamName = 'TOTAL' then
        Continue;

      // Adiciona filtro com LIKE para texto
      if not ParamValue.IsEmpty then
        Filtros.Add(Format('%s LIKE %s', [ParamName, QuotedStr('%' + ParamValue + '%')]));
    end;

    // Monta SQL final
    Query.Add(SQLBase);
    if Filtros.Count > 0 then
    begin
      WhereClause := 'WHERE ' + String.Join(' OR ', Filtros.ToStringArray);
      Query.Add(WhereClause);
    end;
    Query.Add('ORDER BY VEN_CODIGO');
    Query.Open;

    // Monta JSON de retorno
    Query.Dataset.First;
    while not Query.Dataset.Eof do
    begin
      Vendas.BuscaDadosTabela(Query.Dataset.FieldByName('VEN_CODIGO').AsInteger);
      aJson.Add(TJSONObject.ParseJSONValue(Vendas.ToJson) as TJSONObject);
      Query.Dataset.Next;
    end;

    Res.Send<TJSONArray>(aJson);
  finally
    Filtros.Free;
    Vendas.DisposeOf;
  end;
end;

class procedure TVendasController.GetForID(Req: THorseRequest; Res: THorseResponse);
var Vendas: TVendas;
    aJson: TJSONArray;
    id: Integer;
begin
  aJson := TJSONArray.Create;
  id := Req.Params.Items['id'].ToInteger();
  try
    Vendas := TVendas.Create(TDatabase.Connection);
    Vendas.CriaTabela;
    Vendas.BuscaDadosTabela(id);
    Res.Send<TJSONObject>(Vendas.ToJsonObject);
  finally
    Vendas.DisposeOf;
  end;
end;

class procedure TVendasController.ListarVendasSalvas(Req: THorseRequest; Res: THorseResponse);
var
  Query: iQuery;
  Lista: TJSONArray;
  Obj: TJSONObject;
  Fun: Integer;
begin
  Fun := 0;
  if Req.Query.ContainsKey('fun') then
    Fun := Req.Query.Items['fun'].ToInteger;

  Lista := TJSONArray.Create;
  Query := TDatabase.Query;
  Query.Clear;
  Query.Add('SELECT P.PED_CODIGO, P.PED_DATA, P.PED_CLI, P.PED_VALOR, P.PED_FUN, P.PED_TIPO,');
  Query.Add('       COALESCE(C.CLI_NOME, '''') CLI_NOME, COUNT(PE.PE_CODIGO) ITENS');
  Query.Add('FROM PEDIDOS P');
  Query.Add('LEFT JOIN CLIENTES C ON C.CLI_CODIGO = P.PED_CLI');
  Query.Add('LEFT JOIN PED_EST PE ON PE.PE_PED = P.PED_CODIGO');
  Query.Add('WHERE P.PED_TIPO = ''Confirmar''');
  if Fun > 0 then
  begin
    Query.Add('AND P.PED_FUN = :FUN');
    Query.AddParam('FUN', Fun);
  end;
  Query.Add('GROUP BY P.PED_CODIGO, P.PED_DATA, P.PED_CLI, P.PED_VALOR, P.PED_FUN, P.PED_TIPO, C.CLI_NOME');
  Query.Add('ORDER BY P.PED_CODIGO DESC');
  Query.Open;

  while not Query.DataSet.Eof do
  begin
    Obj := TJSONObject.Create;
    Obj.AddPair('codigo', TJSONNumber.Create(Query.DataSet.FieldByName('PED_CODIGO').AsInteger));
    Obj.AddPair('data', FormatDateTime('yyyy-mm-dd', Query.DataSet.FieldByName('PED_DATA').AsDateTime));
    Obj.AddPair('cli', TJSONNumber.Create(Query.DataSet.FieldByName('PED_CLI').AsInteger));
    Obj.AddPair('cliente', Query.DataSet.FieldByName('CLI_NOME').AsString);
    Obj.AddPair('valor', TJSONNumber.Create(Query.DataSet.FieldByName('PED_VALOR').AsCurrency));
    Obj.AddPair('fun', TJSONNumber.Create(Query.DataSet.FieldByName('PED_FUN').AsInteger));
    Obj.AddPair('itensQuantidade', TJSONNumber.Create(Query.DataSet.FieldByName('ITENS').AsInteger));
    Lista.AddElement(Obj);
    Query.DataSet.Next;
  end;

  Res.Send<TJSONArray>(Lista).Status(THTTPStatus.OK);
end;

class procedure TVendasController.SalvarVendaPendente(Req: THorseRequest; Res: THorseResponse);
var
  Query: iQuery;
  Body, ItemObj: TJSONObject;
  ItensValue: TJSONValue;
  Itens: TJSONArray;
  PedidoCodigo, i: Integer;
  ValorTotal, QuantidadeItem, ValorItem: Double;
begin
  if Req.Body.Trim.IsEmpty then
    raise Exception.Create('Dados da venda não informados.');

  Body := TJSONObject.ParseJSONValue(Req.Body) as TJSONObject;
  if not Assigned(Body) then
    raise Exception.Create('JSON inválido para salvar venda.');
  try
    ItensValue := Body.GetValue('itens');
    if not (ItensValue is TJSONArray) then
      raise Exception.Create('A venda não possui itens para salvar.');
    Itens := TJSONArray(ItensValue);
    //if Itens.Count = 0 then
    //  raise Exception.Create('A venda não possui itens para salvar.');

    ValorTotal := JsonFloat(Body, 'valor', 0);
    Query := TDatabase.Query;
    Query.Clear;
    Query.Add('INSERT INTO PEDIDOS (PED_CODIGO, PED_DATA, PED_CLI, PED_VALOR, PED_FUN, PED_TIPO)');
    Query.Add('VALUES (GEN_ID(GEN_PED, 1), :DATA, :CLI, :VALOR, :FUN, ''Confirmar'') RETURNING PED_CODIGO');
    Query.AddParam('DATA', Date);
    Query.AddParam('CLI', JsonInt(Body, 'cli', 1));
    Query.AddParam('VALOR', ValorTotal);
    Query.AddParam('FUN', JsonInt(Body, 'fun', 0));
    Query.Open;
    PedidoCodigo := Query.DataSet.FieldByName('PED_CODIGO').AsInteger;

    for i := 0 to Itens.Count - 1 do
    begin
      ItemObj := Itens.Items[i] as TJSONObject;
      QuantidadeItem := JsonFloat(ItemObj, 'quantidade', 1);
      ValorItem := JsonFloat(ItemObj, 'valor', 0) * QuantidadeItem;
      Query.Clear;
      Query.Add('INSERT INTO PED_EST (PE_CODIGO, PE_QUANTIDADE, PE_PRO, PE_VALOR, PE_NOME,');
      Query.Add('PE_VALORL, PE_VALORR, PE_PED, PE_LUCRO, PE_VALORC, PE_VALORCM,');
      Query.Add('PE_VALORM, PE_LIQUIDO, PE_VALOR2, PE_ALIQUOTA, PE_GTIN, PE_EMBALAGEM,');
      Query.Add('PE_VALORB, PE_DESCONTO, PE_VARIACAO, PE_VALOR_PARTIDA, PE_SEMENTE_TRATADA)');
      Query.Add('VALUES (GEN_ID(GEN_PE, 1), :QUANTIDADE, :PRO, :VALOR, :NOME, 0, :VALOR, :PED, 0, 0, 0, 0, 0, :VALOR, 0, '''', '''', :VALOR, 0, 0, 0, ''N'')');
      Query.AddParam('QUANTIDADE', QuantidadeItem);
      Query.AddParam('PRO', JsonInt(ItemObj, 'produto', 0));
      Query.AddParam('VALOR', ValorItem);
      Query.AddParam('NOME', Copy(JsonString(ItemObj, 'nome', ''), 1, 200));
      Query.AddParam('PED', PedidoCodigo);
      Query.ExecSQL;
    end;

    Res.Status(THTTPStatus.Created).Send<TJSONObject>(
      TJSONObject.Create
        .AddPair('codigo', TJSONNumber.Create(PedidoCodigo))
        .AddPair('message', 'Venda salva com sucesso'));
  finally
    Body.Free;
  end;
end;

class procedure TVendasController.BuscarVendaSalva(Req: THorseRequest; Res: THorseResponse);
var
  Query, ItensQuery: iQuery;
  Pedido, Item: TJSONObject;
  Itens: TJSONArray;
  Codigo: Integer;
begin
  Codigo := Req.Params.Items['id'].ToInteger;
  Query := TDatabase.Query;
  Query.Clear;
  Query.Add('SELECT P.PED_CODIGO, P.PED_DATA, P.PED_CLI, P.PED_VALOR, P.PED_FUN, COALESCE(C.CLI_NOME, '''') CLI_NOME');
  Query.Add('FROM PEDIDOS P LEFT JOIN CLIENTES C ON C.CLI_CODIGO = P.PED_CLI');
  Query.Add('WHERE P.PED_CODIGO = :CODIGO AND P.PED_TIPO = ''Confirmar''');
  Query.AddParam('CODIGO', Codigo);
  Query.Open;
  if Query.DataSet.IsEmpty then
  begin
    Res.Status(THTTPStatus.NotFound).Send<TJSONObject>(TJSONObject.Create.AddPair('error', 'Venda salva não encontrada.'));
    Exit;
  end;

  Pedido := TJSONObject.Create;
  Pedido.AddPair('codigo', TJSONNumber.Create(Query.DataSet.FieldByName('PED_CODIGO').AsInteger));
  Pedido.AddPair('data', FormatDateTime('yyyy-mm-dd', Query.DataSet.FieldByName('PED_DATA').AsDateTime));
  Pedido.AddPair('cli', TJSONNumber.Create(Query.DataSet.FieldByName('PED_CLI').AsInteger));
  Pedido.AddPair('cliente', Query.DataSet.FieldByName('CLI_NOME').AsString);
  Pedido.AddPair('valor', TJSONNumber.Create(Query.DataSet.FieldByName('PED_VALOR').AsCurrency));
  Pedido.AddPair('fun', TJSONNumber.Create(Query.DataSet.FieldByName('PED_FUN').AsInteger));

  Itens := TJSONArray.Create;
  ItensQuery := TDatabase.Query;
  ItensQuery.Clear;
  ItensQuery.Add('SELECT PE.PE_CODIGO, PE.PE_PRO, PE.PE_QUANTIDADE, PE.PE_VALOR,');
  ItensQuery.Add('CASE WHEN COALESCE(PE.PE_QUANTIDADE, 0) = 0 THEN PE.PE_VALOR ELSE PE.PE_VALOR / PE.PE_QUANTIDADE END PE_VALOR_UNIT,');
  ItensQuery.Add('PE.PE_NOME, COALESCE(P.PRO_GRU, 0) PRO_GRU, COALESCE(P.PRO_BALANCA, ''N'') PRO_BALANCA');
  ItensQuery.Add('FROM PED_EST PE LEFT JOIN PRODUTOS P ON P.PRO_CODIGO = PE.PE_PRO');
  ItensQuery.Add('WHERE PE.PE_PED = :PED ORDER BY PE.PE_CODIGO');
  ItensQuery.AddParam('PED', Codigo);
  ItensQuery.Open;
  while not ItensQuery.DataSet.Eof do
  begin
    Item := TJSONObject.Create;
    Item.AddPair('codigo', TJSONNumber.Create(ItensQuery.DataSet.FieldByName('PE_CODIGO').AsInteger));
    Item.AddPair('produto', TJSONNumber.Create(ItensQuery.DataSet.FieldByName('PE_PRO').AsInteger));
    Item.AddPair('quantidade', TJSONNumber.Create(ItensQuery.DataSet.FieldByName('PE_QUANTIDADE').AsFloat));
    Item.AddPair('valor', TJSONNumber.Create(ItensQuery.DataSet.FieldByName('PE_VALOR_UNIT').AsCurrency));
    Item.AddPair('nome', ItensQuery.DataSet.FieldByName('PE_NOME').AsString);
    Item.AddPair('codGrupo', TJSONNumber.Create(ItensQuery.DataSet.FieldByName('PRO_GRU').AsInteger));
    Item.AddPair('grade', TJSONNumber.Create(0));
    Item.AddPair('estado', '');
    Item.AddPair('obs', '');
    Item.AddPair('usuario', TJSONNumber.Create(Query.DataSet.FieldByName('PED_FUN').AsInteger));
    Item.AddPair('idAgrupamento', '');
    Item.AddPair('isBebida', TJSONBool.Create(False));
    Item.AddPair('isPastel', TJSONBool.Create(False));
    Item.AddPair('complementos', TJSONArray.Create);
    Item.AddPair('opcoesNiveis', TJSONArray.Create);
    Itens.AddElement(Item);
    ItensQuery.DataSet.Next;
  end;
  Pedido.AddPair('itens', Itens);
  Res.Send<TJSONObject>(Pedido).Status(THTTPStatus.OK);
end;

class procedure TVendasController.ExcluirVendaSalva(Req: THorseRequest; Res: THorseResponse);
var
  Query: iQuery;
  Codigo: Integer;
begin
  Codigo := Req.Params.Items['id'].ToInteger;
  Query := TDatabase.Query;
  Query.Clear;
  Query.Add('DELETE FROM PED_EST WHERE PE_PED = :CODIGO');
  Query.AddParam('CODIGO', Codigo);
  Query.ExecSQL;
  Query.Clear;
  Query.Add('DELETE FROM PEDIDOS WHERE PED_CODIGO = :CODIGO AND PED_TIPO = ''Confirmar''');
  Query.AddParam('CODIGO', Codigo);
  Query.ExecSQL;
  Res.Send<TJSONObject>(TJSONObject.Create.AddPair('message', 'Venda salva removida')).Status(THTTPStatus.OK);
end;
class procedure TVendasController.Post(Req: THorseRequest; Res: THorseResponse);
var 
	Vendas: TVendas;
  i: Integer;
  OperacaoVenda: iOperacoesStrategy;
  BancoDados: iConnection;
  IndiceConexao: Integer;
  Conexao: TFDConnection;
  Transacao: TFDTransaction;
  Resposta: TJSONObject;
begin
  TMonitor.Enter(VendaPostLock);
  try
  OperacaoVenda := nil;
  Resposta := nil;
  Transacao := nil;
  IndiceConexao := -1;
  BancoDados := TDatabase.Connection;
  IndiceConexao := BancoDados.Connected;
  Conexao := TFDConnection(BancoDados.GetListaConexoes[IndiceConexao]);
  Transacao := TFDTransaction.Create(nil);
  try
    Transacao.Connection := Conexao;
    Vendas := TVendas.Create(Conexao, Transacao);
//  Vendas.CriaTabela;
    Vendas := Vendas.fromJson<TVendas>(Req.Body);
    Transacao.Options.Params.Clear;
    Transacao.Options.Params.Add('write');
    Transacao.Options.Params.Add('read_committed');
    Transacao.Options.Params.Add('rec_version');
    Transacao.Options.Params.Add('nowait');
    Transacao.StartTransaction;
    try
      OperacaoVenda := TOperacaoVenda.New;
      OperacaoVenda.SetContextoTransacao(Conexao, Transacao);
      OperacaoVenda.SetOperacao(Vendas);
      //tratamento para os itens
      if Assigned(Vendas.Itens) then
      begin
        for i := Low(Vendas.Itens) to High(Vendas.Itens) do
        begin
          OperacaoVenda.SetItens(Vendas.Itens[i]);
        end;
      end;
      //insere operacao Venda
      OperacaoVenda.SetPed_Fat(TPedFat(Vendas.PedFat));
      for i := Low(Vendas.PedFat.PFParcelas) to High(Vendas.PedFat.PFParcelas) do
      begin
        OperacaoVenda.SetPF_Parcela(Vendas.PedFat.PFParcelas[i]);
      end;
      OperacaoVenda.SetTipoFatura(TTipoFatura.Vista);
      OperacaoVenda.InsereOperacao;
      OperacaoVenda.InsereItens;
      OperacaoVenda.InserePedFat;
      OperacaoVenda.InserePFParcela;
      OperacaoVenda.InsereFaturamento;
      Transacao.Commit;
    except
      if Transacao.Active then
        Transacao.Rollback;
      raise;
    end;
    Resposta := Vendas.ToJsonObject;
    if Assigned(Resposta) and Assigned(OperacaoVenda) then
      Resposta.AddPair('davCodigo', TJSONNumber.Create(OperacaoVenda.CodigoDAV));
  finally
    OperacaoVenda := nil;
    if Assigned(Transacao) then
    begin
      if Transacao.Active then
        Transacao.Rollback;
      Transacao.DisposeOf;
    end;
    if IndiceConexao >= 0 then
      BancoDados.Disconnected(IndiceConexao);
  end;
  Res.Send<TJSONObject>(Resposta);
  finally
    TMonitor.Exit(VendaPostLock);
  end;
end;

class procedure TVendasController.Put(Req: THorseRequest; Res: THorseResponse);
var Vendas: TVendas;
begin
  try
    Vendas := TVendas.Create(TDatabase.Connection).fromJson<TVendas>(Req.Body);
    Vendas.CriaTabela;
    Vendas.SalvaNoBanco(1);
    Res.Send<TJSONObject>(Vendas.ToJsonObject);
  finally
    Vendas.DisposeOf;
  end;
end;

class procedure TVendasController.Router;
begin
  THorse.Group
        .Prefix('/v1')
        .Route('/vendas')
          .Get(Get)
          .Post(Post)
          .Put(Put)
        .&End
        .Group
        .Prefix('/v1')
        .Route('/vendas/salvas')
          .Get(ListarVendasSalvas)
          .Post(SalvarVendaPendente)
        .&End
        .Group
        .Prefix('/v1')
        .Route('/vendas/salvas/:id')
          .Get(BuscarVendaSalva)
          .Delete(ExcluirVendaSalva)
        .&End
        .Group
        .Prefix('/v1')
        .Route('/vendas/:id')
          .Get(GetForID)
          .Delete(Delete)
        .&End
end;

initialization
  VendaPostLock := TObject.Create;
  Swagger
  .Path('vendas')
      .Tag('Vendas')
      .GET('Lista Todos(as)', 'Lista todos(as) os(as) Vendass')
        .AddResponse(200, 'Operação bem Sucedida')
          .Schema(TVendasResponse)
          .IsArray(True)
        .&End
        .AddResponse(400).&End
        .AddResponse(500).&End
      .&End
      .POST('Criar Vendas', 'Cria um(a) novo(a) Vendas')
        .AddParamBody('Dados do(a) Vendas', 'Vendas')
          .Required(True)
          .Schema(TVendasResponse)
        .&End
        .AddResponse(201, 'Created')
          .Schema(TVendasResponse)
        .&End
        .AddResponse(400, 'BadRequest')
          .Schema(TAPIError)
        .&End
        .AddResponse(500).&End
      .&End
      .PUT('Atualiza Vendas', 'Atualiza os dados de um(a) Vendas')
        .AddParamBody('Dados do(a) Vendas', 'Vendas')
          .Required(True)
          .Schema(TVendasResponse)
        .&End
        .AddResponse(200, 'Ok')
          .Schema(TVendasResponse)
        .&End
        .AddResponse(400, 'BadRequest')
          .Schema(TAPIError)
        .&End
        .AddResponse(500).&End
      .&End
    .&End
    .Path('vendas/{id}')
      .Tag('Vendas')
      .GET('Obtem um(a) Vendas')
        .AddParamPath('id', 'Id do(a) Vendas para buscar')
          .Required(True)
          .Schema(SWAG_INTEGER)
        .&End
        .AddResponse(200, 'Operação bem Sucedida')
          .Schema(TVendas)
        .&End
        .AddResponse(404, 'Vendas não encontrado(a)').&End
        .AddResponse(400, 'BadRequest')
          .Schema(TAPIError)
        .&End
        .AddResponse(500).&End
      .&End
      .DELETE('Apagar um(a) Vendas')
        .AddParamPath('id', 'id do(a) Vendas para deletar')
          .Required(True)
          .Schema(SWAG_INTEGER)
        .&End
        .AddResponse(404, 'Vendas não encontrado(a)').&End
        .AddResponse(400, 'BadRequest')
          .Schema(TAPIError)
        .&End
        .AddResponse(500).&End
      .&End
    .&End
  .&End

finalization
  VendaPostLock.Free;

end.
