unit UnitModelos.Controller;

interface

uses
  Horse,
  Horse.Commons,
  Classes,
  SysUtils,
  System.Json,
  FireDAC.Comp.Client;

type
  TModelosController = class
  public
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
  UnitModelos.Model,
  UnitTabela.Helpers;

class procedure TModelosController.Router;
begin
  THorse.Get('/v1/modelos', Get);
  THorse.Get('/v1/modelos/:id', GetForID);
  THorse.Post('/v1/modelos', Post);
  THorse.Put('/v1/modelos/:id', Put);
  THorse.Delete('/v1/modelos/:id', Delete);
end;

class procedure TModelosController.Delete(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Modelos: TModelos;
  id: Integer;
begin
  try
    id := Req.Params.Items['id'].ToInteger();
    Modelos := TModelos.Create(TDatabase.Connection);
    Modelos.Apagar(id);
    Res.Send('').Status(THTTPStatus.NoContent);
  finally
    Modelos.DisposeOf;
  end;
end;

class procedure TModelosController.Get(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Modelos: TModelos;
  aJson: TJSONArray;
  Query: iQuery;
  CodGrupo, CodSubGrupo: Integer;
begin
  aJson := TJSONArray.Create;
  Query := TDatabase.Query;
  try
    Modelos := TModelos.Create(TDatabase.Connection);
    try
      Modelos.BuscaDadosTabela(GeraCodigo('MODELOS', 'MOD_CODIGO') - 1);
    except
      Modelos.BuscaDadosTabela(1);
    end;

    Query.Clear;
    Query.Add('SELECT MOD_CODIGO, MOD_NOME, MOD_GRUPO, MOD_SUBGRUPO FROM MODELOS WHERE 1=1');

    if Req.Query.ContainsKey('grupo') then
    begin
      CodGrupo := Req.Query.Items['grupo'].ToInteger;
      if CodGrupo > 0 then
      begin
        Query.Add(' AND (MOD_GRUPO = :GRUPO OR MOD_GRUPO IS NULL OR MOD_GRUPO = 0)');
        Query.AddParam('GRUPO', CodGrupo);
      end;
    end;

    if Req.Query.ContainsKey('subgrupo') then
    begin
      CodSubGrupo := Req.Query.Items['subgrupo'].ToInteger;
      if CodSubGrupo > 0 then
      begin
        Query.Add(' AND (MOD_SUBGRUPO = :SUBGRUPO OR MOD_SUBGRUPO IS NULL OR MOD_SUBGRUPO = 0)');
        Query.AddParam('SUBGRUPO', CodSubGrupo);
      end;
    end;

    Query.Add(' ORDER BY MOD_NOME');
    Query.Open;
    Query.Dataset.First;

    while not Query.Dataset.Eof do
    begin
      Modelos.BuscaDadosTabela(Query.Dataset.FieldByName('MOD_CODIGO').AsInteger);
      aJson.Add(TJSONObject.ParseJSONValue(Modelos.ToJson) as TJSONObject);
      Query.Dataset.Next;
    end;

    Res.Send<TJSONArray>(aJson);
  finally
    Modelos.DisposeOf;
  end;
end;

class procedure TModelosController.GetForID(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Modelos: TModelos;
  id: Integer;
begin
  id := Req.Params.Items['id'].ToInteger();
  try
    Modelos := TModelos.Create(TDatabase.Connection);
    Modelos.BuscaDadosTabela(id);
    Res.Send<TJSONObject>(TJSONObject.ParseJSONValue(Modelos.ToJson) as TJSONObject);
  finally
    Modelos.DisposeOf;
  end;
end;

class procedure TModelosController.Post(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Modelos: TModelos;
  LBodyObj: TJSONObject;
begin
  try
    LBodyObj := Req.Body<TJSONObject>;
    Modelos := TModelos.Create(TDatabase.Connection).fromJson<TModelos>(Req.Body);
    if Modelos.Codigo = 0 then
      Modelos.Codigo := Modelos.GeraCodigo('MOD_CODIGO');

    if Assigned(LBodyObj) then
    begin
      if LBodyObj.GetValue('nome') <> nil then
        Modelos.Nome := LBodyObj.GetValue<string>('nome')
      else if LBodyObj.GetValue('mod_nome') <> nil then
        Modelos.Nome := LBodyObj.GetValue<string>('mod_nome');

      if LBodyObj.GetValue('grupo') <> nil then
        Modelos.Grupo := LBodyObj.GetValue<Integer>('grupo')
      else if LBodyObj.GetValue('mod_grupo') <> nil then
        Modelos.Grupo := LBodyObj.GetValue<Integer>('mod_grupo');

      if LBodyObj.GetValue('subgrupo') <> nil then
        Modelos.SubGrupo := LBodyObj.GetValue<Integer>('subgrupo')
      else if LBodyObj.GetValue('mod_subgrupo') <> nil then
        Modelos.SubGrupo := LBodyObj.GetValue<Integer>('mod_subgrupo');
    end;

    Modelos.Cadastrar := 'S';
    Modelos.SalvaNoBanco;
    Res.Send<TJSONObject>(TJSONObject.ParseJSONValue(Modelos.ToJson) as TJSONObject).Status(THTTPStatus.Created);
  finally
    Modelos.DisposeOf;
  end;
end;

class procedure TModelosController.Put(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Modelos: TModelos;
  id: Integer;
  LBodyObj: TJSONObject;
begin
  try
    id := Req.Params.Items['id'].ToInteger();
    LBodyObj := Req.Body<TJSONObject>;
    Modelos := TModelos.Create(TDatabase.Connection).fromJson<TModelos>(Req.Body);
    Modelos.Codigo := id;

    if Assigned(LBodyObj) then
    begin
      if LBodyObj.GetValue('nome') <> nil then
        Modelos.Nome := LBodyObj.GetValue<string>('nome')
      else if LBodyObj.GetValue('mod_nome') <> nil then
        Modelos.Nome := LBodyObj.GetValue<string>('mod_nome');

      if LBodyObj.GetValue('grupo') <> nil then
        Modelos.Grupo := LBodyObj.GetValue<Integer>('grupo')
      else if LBodyObj.GetValue('mod_grupo') <> nil then
        Modelos.Grupo := LBodyObj.GetValue<Integer>('mod_grupo');

      if LBodyObj.GetValue('subgrupo') <> nil then
        Modelos.SubGrupo := LBodyObj.GetValue<Integer>('subgrupo')
      else if LBodyObj.GetValue('mod_subgrupo') <> nil then
        Modelos.SubGrupo := LBodyObj.GetValue<Integer>('mod_subgrupo');
    end;

    Modelos.Cadastrar := 'S';
    Modelos.SalvaNoBanco;
    Res.Send<TJSONObject>(TJSONObject.ParseJSONValue(Modelos.ToJson) as TJSONObject).Status(THTTPStatus.OK);
  finally
    Modelos.DisposeOf;
  end;
end;

end.
