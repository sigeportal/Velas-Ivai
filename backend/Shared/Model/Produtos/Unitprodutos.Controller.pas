unit Unitprodutos.Controller;

interface
uses
  Horse,
  Horse.Commons,
  Horse.GBSwagger,
  Classes,
  SysUtils,
  System.Json;

type
  TprodutosController = class
    class procedure Router;
    class procedure Get(Req: THorseRequest; Res: THorseResponse);
    class procedure GetForID(Req: THorseRequest; Res: THorseResponse);
    class procedure Post(Req: THorseRequest; Res: THorseResponse);
    class procedure Put(Req: THorseRequest; Res: THorseResponse);
    class procedure Delete(Req: THorseRequest; Res: THorseResponse);
  end;

implementation

{ TprodutosController }

uses
  UnitConnection.Model.Interfaces,
  UnitDatabase,
  UnitFunctions,
  Unitprodutos.Model,
  UnitConstants,
  UnitTabela.Helpers;

class procedure TprodutosController.Delete(Req: THorseRequest; Res: THorseResponse);
var produtos: Tprodutos;
  id: Integer;
begin
  try
    id := Req.Params.Items['id'].ToInteger();
    produtos := Tprodutos.Create(TDatabase.Connection);
    produtos.Apagar(id);
    Res.Send('').Status(THTTPStatus.NoContent);
  finally
    produtos.DisposeOf;
  end;
end;

class procedure TprodutosController.Get(Req: THorseRequest; Res: THorseResponse);
var
  produtos: Tprodutos;
  aJson: TJSONArray;
  Query: iQuery;
  Filtros: TStringList;
  ParamName, ParamValue, QueryParams: string;
  i: Integer;
  Limite: Integer;
  Pagina: Integer;
  Pular: Integer;
  SQLBase: string;
  WhereClause: string;
begin
  aJson := TJSONArray.Create;
  Query := TDatabase.Query;
  produtos := Tprodutos.Create(TDatabase.Connection);
  produtos.CriaTabela;
  Filtros := TStringList.Create;
  try
    // Obtem parametros de paginacao (page e limit)
    Limite := 10; // Valor padrao
    Pagina := 1;  // Valor padrao (primeira pagina)
    
    if Req.Query.ContainsKey('limit') then
      Limite := Req.Query.Items['limit'].ToInteger();
    if Req.Query.ContainsKey('page') then
      Pagina := Req.Query.Items['page'].ToInteger();
    
    // Calcula o SKIP baseado na pagina e limite
    if Pagina < 1 then
      Pagina := 1;
    Pular := (Pagina - 1) * Limite;
    
    // Monta SELECT com paginacao
    if Limite > 0 then
      SQLBase := Format('SELECT FIRST %d SKIP %d DISTINCT PRO_CODIGO FROM PRODUTOS', [Limite, Pular])
    else
      SQLBase := 'SELECT DISTINCT PRO_CODIGO FROM PRODUTOS';

    // Monta filtros dinamicos
    for QueryParams in Req.Query.Dictionary.Keys do
    begin
    	ParamName := QueryParams.ToUpper;
      ParamValue := Req.Query.Items[ParamName].Replace('''', '');

      // Ignora par metros de controle
      if (ParamName = 'LIMIT') or (ParamName = 'PAGE') then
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
    Query.Add('ORDER BY PRO_CODIGO');
    Query.Open;

    // Monta JSON de retorno
    Query.Dataset.First;
    while not Query.Dataset.Eof do
    begin
      produtos.BuscaDadosTabela(Query.Dataset.FieldByName('PRO_CODIGO').AsInteger);
      aJson.Add(TJSONObject.ParseJSONValue(produtos.ToJson) as TJSONObject);
      Query.Dataset.Next;
    end;

    Res.Send<TJSONArray>(aJson);
  finally
    Filtros.Free;
    produtos.DisposeOf;
  end;
end;

class procedure TprodutosController.GetForID(Req: THorseRequest; Res: THorseResponse);
var produtos: Tprodutos;
    aJson: TJSONArray;
    id: Integer;
begin
  aJson := TJSONArray.Create;
  id := Req.Params.Items['id'].ToInteger();
  try
    produtos := Tprodutos.Create(TDatabase.Connection);
    produtos.CriaTabela;
    produtos.BuscaDadosTabela(id);
    Res.Send<TJSONObject>(produtos.ToJsonObject);
  finally
    produtos.DisposeOf;
  end;
end;

class procedure TprodutosController.Post(Req: THorseRequest; Res: THorseResponse);
var produtos: Tprodutos;
begin
  try
    produtos := Tprodutos.Create(TDatabase.Connection).fromJson<Tprodutos>(Req.Body);
    produtos.CriaTabela;
    if produtos.Codigo = 0 then
        produtos.Codigo := GeraCodigo('PRODUTOS', 'PRO_CODIGO');
    produtos.SalvaNoBanco(1);
    Res.Send<TJSONObject>(produtos.ToJsonObject);
  finally
    produtos.DisposeOf;
  end;
end;

class procedure TprodutosController.Put(Req: THorseRequest; Res: THorseResponse);
var produtos: Tprodutos;
begin
  try
    produtos := Tprodutos.Create(TDatabase.Connection).fromJson<Tprodutos>(Req.Body);
    produtos.CriaTabela;
    produtos.SalvaNoBanco(1);
    Res.Send<TJSONObject>(produtos.ToJsonObject);
  finally
    produtos.DisposeOf;
  end;
end;

class procedure TprodutosController.Router;
begin
  THorse.Group
        .Prefix('/v1')
        .Route('/produtos')
          .Get(Get)
          .Post(Post)
          .Put(Put)
        .&End
        .Group
        .Prefix('/v1')
        .Route('/produtos/:id')
          .Get(GetForID)
          .Delete(Delete)
        .&End
end;

initialization
    Swagger
	.BasePath('v1')
    .Path('produtos')
      .Tag('produtos')
      .GET('Lista Todos(as)', 'Lista todos(as) os(as) produtoss')
        .AddResponse(200, 'Operação bem Sucedida')
          .Schema(Tprodutos)
          .IsArray(True)
        .&End
        .AddResponse(400).&End
        .AddResponse(500).&End
      .&End
      .POST('Criar produtos', 'Cria um(a) novo(a) produtos')
        .AddParamBody('Dados do(a) produtos', 'produtos')
          .Required(True)
          .Schema(Tprodutos)
        .&End
        .AddResponse(201, 'Created')
          .Schema(Tprodutos)
        .&End
        .AddResponse(400, 'BadRequest')
          .Schema(TAPIError)
        .&End
        .AddResponse(500).&End
      .&End
      .PUT('Atualiza produtos', 'Atualiza os dados de um(a) produtos')
        .AddParamBody('Dados do(a) produtos', 'produtos')
          .Required(True)
          .Schema(Tprodutos)
        .&End
        .AddResponse(200, 'Ok')
          .Schema(Tprodutos)
        .&End
        .AddResponse(400, 'BadRequest')
          .Schema(TAPIError)
        .&End
        .AddResponse(500).&End
      .&End
    .&End
  .&End
  .BasePath('v1')
    .Path('produtos/{id}')
      .Tag('produtos')
      .GET('Obtem um(a) produtos')
        .AddParamPath('id', 'Id do(a) produtos para buscar')
          .Required(True)
          .Schema(SWAG_INTEGER)
        .&End
        .AddResponse(200, 'Operação bem Sucedida')
          .Schema(Tprodutos)
        .&End
        .AddResponse(404, 'produtos não encontrado(a)').&End
        .AddResponse(400, 'BadRequest')
          .Schema(TAPIError)
        .&End
        .AddResponse(500).&End
      .&End
      .DELETE('Apagar um(a) produtos')
        .AddParamPath('id', 'id do(a) produtos para deletar')
          .Required(True)
          .Schema(SWAG_INTEGER)
        .&End
        .AddResponse(404, 'produtos não encontrado(a)').&End
        .AddResponse(400, 'BadRequest')
          .Schema(TAPIError)
        .&End
        .AddResponse(500).&End
      .&End
    .&End
  .&End

end.
