unit UnitFuncionarios.Controller;

interface
uses
  Horse,
  Horse.Commons,
  Classes,
  SysUtils,
  System.Json;

type
  TFuncionariosController = class
    class procedure Router;
    class procedure Get(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure GetForID(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure Post(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure Put(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure Delete(Req: THorseRequest; Res: THorseResponse; Next: TProc);
  end;

implementation

uses
  UnitConnection.Model.Interfaces,
  UnitDatabase,
  UnitFunctions,
  UnitFuncionarios.Model,
  UnitTabela.Helpers;

class procedure TFuncionariosController.Delete(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var Funcionarios: TFuncionarios;
  id: Integer;
begin
  try
    id := Req.Params.Items['id'].ToInteger();
    Funcionarios := TFuncionarios.Create(TDatabase.Connection);
    Funcionarios.Apagar(id);
    Res.Send('').Status(THTTPStatus.NoContent);
  finally
    Funcionarios.DisposeOf;
  end;
end;

class procedure TFuncionariosController.Get(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  aJson: TJSONArray;
  ItemObj: TJSONObject;
  Query: iQuery;
begin
  aJson := TJSONArray.Create;
  Query := TDatabase.Query;
  try
    Query.Open('SELECT FUN_CODIGO, FUN_NOME, COALESCE(FUN_COMISSAO, 0) AS FUN_COMISSAO, FUN_CPF, FUN_FONE, FUN_ESTADO ' +
               'FROM FUNCIONARIOS WHERE (FUN_ESTADO IS NULL OR UPPER(TRIM(FUN_ESTADO)) NOT IN (''INATIVO'', ''INATIVOS'', ''DEMITIDO'', ''DESLIGADO'')) ORDER BY FUN_NOME');

    if Query.Dataset.IsEmpty then
    begin
      Query.Clear;
      Query.Open('SELECT FUN_CODIGO, FUN_NOME, COALESCE(FUN_COMISSAO, 0) AS FUN_COMISSAO, FUN_CPF, FUN_FONE, FUN_ESTADO ' +
                 'FROM FUNCIONARIOS ORDER BY FUN_NOME');
    end;

    Query.Dataset.First;
    while not Query.Dataset.Eof do
    begin
      ItemObj := TJSONObject.Create;
      ItemObj.AddPair('codigo', TJSONNumber.Create(Query.Dataset.FieldByName('FUN_CODIGO').AsInteger));
      ItemObj.AddPair('FUN_CODIGO', TJSONNumber.Create(Query.Dataset.FieldByName('FUN_CODIGO').AsInteger));
      ItemObj.AddPair('nome', Query.Dataset.FieldByName('FUN_NOME').AsString);
      ItemObj.AddPair('FUN_NOME', Query.Dataset.FieldByName('FUN_NOME').AsString);
      ItemObj.AddPair('comissao', TJSONNumber.Create(Query.Dataset.FieldByName('FUN_COMISSAO').AsFloat));
      ItemObj.AddPair('FUN_COMISSAO', TJSONNumber.Create(Query.Dataset.FieldByName('FUN_COMISSAO').AsFloat));
      ItemObj.AddPair('cpf', Query.Dataset.FieldByName('FUN_CPF').AsString);
      ItemObj.AddPair('fone', Query.Dataset.FieldByName('FUN_FONE').AsString);
      ItemObj.AddPair('estado', Query.Dataset.FieldByName('FUN_ESTADO').AsString);
      aJson.AddElement(ItemObj);
      Query.Dataset.Next;
    end;
    Res.Send<TJSONArray>(aJson);
  except
    on E: Exception do
      Res.Status(THTTPStatus.InternalServerError).Send(E.Message);
  end;
end;

class procedure TFuncionariosController.GetForID(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  ItemObj: TJSONObject;
  Query: iQuery;
  id: Integer;
begin
  id := Req.Params.Items['id'].ToInteger();
  Query := TDatabase.Query;
  try
    Query.Add('SELECT FUN_CODIGO, FUN_NOME, COALESCE(FUN_COMISSAO, 0) AS FUN_COMISSAO, FUN_CPF, FUN_FONE, FUN_ESTADO ');
    Query.Add('FROM FUNCIONARIOS WHERE FUN_CODIGO = :CODIGO');
    Query.AddParam('CODIGO', id);
    Query.Open;

    if not Query.Dataset.IsEmpty then
    begin
      ItemObj := TJSONObject.Create;
      ItemObj.AddPair('codigo', TJSONNumber.Create(Query.Dataset.FieldByName('FUN_CODIGO').AsInteger));
      ItemObj.AddPair('FUN_CODIGO', TJSONNumber.Create(Query.Dataset.FieldByName('FUN_CODIGO').AsInteger));
      ItemObj.AddPair('nome', Query.Dataset.FieldByName('FUN_NOME').AsString);
      ItemObj.AddPair('FUN_NOME', Query.Dataset.FieldByName('FUN_NOME').AsString);
      ItemObj.AddPair('comissao', TJSONNumber.Create(Query.Dataset.FieldByName('FUN_COMISSAO').AsFloat));
      ItemObj.AddPair('cpf', Query.Dataset.FieldByName('FUN_CPF').AsString);
      ItemObj.AddPair('fone', Query.Dataset.FieldByName('FUN_FONE').AsString);
      ItemObj.AddPair('estado', Query.Dataset.FieldByName('FUN_ESTADO').AsString);
      Res.Send<TJSONObject>(ItemObj);
    end
    else
      Res.Status(THTTPStatus.NotFound).Send('');
  except
    on E: Exception do
      Res.Status(THTTPStatus.InternalServerError).Send(E.Message);
  end;
end;

class procedure TFuncionariosController.Post(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var Funcionarios: TFuncionarios;
begin
  try
    Funcionarios := TFuncionarios.Create(TDatabase.Connection).fromJson<TFuncionarios>(Req.Body);
    if Funcionarios.Codigo = 0 then
      Funcionarios.Codigo := Funcionarios.GeraCodigo('FUN_CODIGO');
    Funcionarios.SalvaNoBanco(0);
    Res.Send<TJSONObject>(TJSONObject.ParseJSONValue(Funcionarios.ToJson) as TJSONObject).Status(THTTPStatus.Created);
  finally
    Funcionarios.DisposeOf;
  end;
end;

class procedure TFuncionariosController.Put(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var Funcionarios: TFuncionarios;
begin
  try
    Funcionarios := TFuncionarios.Create(TDatabase.Connection).fromJson<TFuncionarios>(Req.Body);
    Funcionarios.SalvaNoBanco(1);
    Res.Send<TJSONObject>(TJSONObject.ParseJSONValue(Funcionarios.ToJson) as TJSONObject);
  finally
    Funcionarios.DisposeOf;
  end;
end;

class procedure TFuncionariosController.Router;
begin
  THorse.Group
        .Prefix('/v1')
        .Route('/funcionarios')
          .Get(Get)
          .Post(Post)
          .Put(Put)
        .&End
        .Group
        .Prefix('/v1')
        .Route('/vendedores')
          .Get(Get)
        .&End
        .Group
        .Prefix('/v1')
        .Route('/funcionarios/:id')
          .Get(GetForID)
          .Delete(Delete)
        .&End;
end;

end.
