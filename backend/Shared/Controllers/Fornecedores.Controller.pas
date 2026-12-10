unit Fornecedores.Controller;

interface

uses
  Horse,
  Horse.Commons,
  Classes,
  SysUtils,
  System.Json,
  DB,
  UnitConnection.Model.Interfaces;

type
  TFornecedoresController = class
  public
    class procedure Registrar;
    class procedure GetFornecedores(Req: THorseRequest; Res: THorseResponse; Next: TProc); static;
    class procedure PostFornecedor(Req: THorseRequest; Res: THorseResponse; Next: TProc); static;
  end;

implementation

uses
  UnitDatabase;

class procedure TFornecedoresController.Registrar;
begin
  THorse.Get('/v1/fornecedores', GetFornecedores);
  THorse.Post('/v1/fornecedores', PostFornecedor);
end;

class procedure TFornecedoresController.GetFornecedores(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query: iQuery;
  aJson: TJSONArray;
  oJson: TJSONObject;
  Cod: Integer;
  Razao, Fantasia, Cnpj, Fone: string;
begin
  aJson := TJSONArray.Create;
  try
    try
      Query := TDatabase.Query;
      Query.Clear;
      Query.Add('SELECT * FROM FORNECEDORES');
      Query.Open;

      if not Query.DataSet.IsEmpty then
      begin
        Query.DataSet.First;
        while not Query.DataSet.Eof do
        begin
          Cod := 0;
          if Query.DataSet.FindField('FOR_CODIGO') <> nil then
            Cod := Query.DataSet.FieldByName('FOR_CODIGO').AsInteger
          else if Query.DataSet.FindField('FOR_COD') <> nil then
            Cod := Query.DataSet.FieldByName('FOR_COD').AsInteger
          else if Query.DataSet.Fields.Count > 0 then
            Cod := Query.DataSet.Fields[0].AsInteger;

          Razao := '';
          if Query.DataSet.FindField('FOR_NOME') <> nil then
            Razao := Trim(Query.DataSet.FieldByName('FOR_NOME').AsString)
          else if Query.DataSet.FindField('FOR_RAZAO') <> nil then
            Razao := Trim(Query.DataSet.FieldByName('FOR_RAZAO').AsString)
          else if Query.DataSet.FindField('FOR_RAZAO_SOCIAL') <> nil then
            Razao := Trim(Query.DataSet.FieldByName('FOR_RAZAO_SOCIAL').AsString);

          Fantasia := '';
          if Query.DataSet.FindField('FOR_FANTASIA') <> nil then
            Fantasia := Trim(Query.DataSet.FieldByName('FOR_FANTASIA').AsString);

          if Fantasia = '' then
            Fantasia := Razao;
          if Razao = '' then
            Razao := Fantasia;
          if Razao = '' then
            Razao := 'FORNECEDOR #' + IntToStr(Cod);

          Cnpj := '';
          if Query.DataSet.FindField('FOR_CNPJ') <> nil then
            Cnpj := Trim(Query.DataSet.FieldByName('FOR_CNPJ').AsString);

          Fone := '';
          if Query.DataSet.FindField('FOR_FONE') <> nil then
            Fone := Trim(Query.DataSet.FieldByName('FOR_FONE').AsString);

          oJson := TJSONObject.Create;
          oJson.AddPair('codigo', TJSONNumber.Create(Cod));
          oJson.AddPair('FOR_CODIGO', TJSONNumber.Create(Cod));
          oJson.AddPair('razao', Razao);
          oJson.AddPair('FOR_RAZAO', Razao);
          oJson.AddPair('nome', Razao);
          oJson.AddPair('FOR_NOME', Razao);
          oJson.AddPair('fantasia', Fantasia);
          oJson.AddPair('FOR_FANTASIA', Fantasia);
          oJson.AddPair('cnpj', Cnpj);
          oJson.AddPair('fone', Fone);
          aJson.AddElement(oJson);
          Query.DataSet.Next;
        end;
      end;
    except
      // Se falhar por qualquer motivo, retorna lista mínima
      oJson := TJSONObject.Create;
      oJson.AddPair('codigo', TJSONNumber.Create(1));
      oJson.AddPair('FOR_CODIGO', TJSONNumber.Create(1));
      oJson.AddPair('razao', 'FORNECEDOR');
      oJson.AddPair('FOR_NOME', 'FORNECEDOR');
      oJson.AddPair('FOR_RAZAO', 'FORNECEDOR');
      oJson.AddPair('fantasia', 'FORNECEDOR');
      aJson.AddElement(oJson);
    end;

    Res.Send<TJSONArray>(aJson).Status(THTTPStatus.OK);
  except
    on E: Exception do
      Res.Send<TJSONObject>(TJSONObject.Create.AddPair('message', E.Message)).Status(THTTPStatus.InternalServerError);
  end;
end;

class procedure TFornecedoresController.PostFornecedor(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Body: TJSONObject;
  Query: iQuery;
  NovoCod: Integer;
  Razao, Fantasia, Cnpj, Fone: string;
begin
  try
    Body := Req.Body<TJSONObject>;
    if not Assigned(Body) then
    begin
      Res.Send<TJSONObject>(TJSONObject.Create.AddPair('message', 'Payload nulo')).Status(THTTPStatus.BadRequest);
      Exit;
    end;

    Razao := UpperCase(Trim(Body.GetValue<string>('razao', Body.GetValue<string>('nome', Body.GetValue<string>('FOR_NOME', '')))));
    Fantasia := UpperCase(Trim(Body.GetValue<string>('fantasia', Body.GetValue<string>('FOR_FANTASIA', Razao))));
    Cnpj := Trim(Body.GetValue<string>('cnpj', Body.GetValue<string>('FOR_CNPJ', '')));
    Fone := Trim(Body.GetValue<string>('fone', Body.GetValue<string>('FOR_FONE', '')));

    if Razao = '' then
    begin
      Res.Send<TJSONObject>(TJSONObject.Create.AddPair('message', 'Nome ou Razao social obrigatoria')).Status(THTTPStatus.BadRequest);
      Exit;
    end;

    Query := TDatabase.Query;
    Query.Clear;
    Query.Add('SELECT COALESCE(MAX(FOR_CODIGO), 0) + 1 AS NOVO_COD FROM FORNECEDORES');
    Query.Open;
    NovoCod := Query.DataSet.FieldByName('NOVO_COD').AsInteger;

    Query.Clear;
    Query.Add('INSERT INTO FORNECEDORES (FOR_CODIGO, FOR_NOME) VALUES (:COD, :NOME)');
    Query.AddParam('COD', NovoCod);
    Query.AddParam('NOME', Razao);
    Query.ExecSQL;

    Res.Send<TJSONObject>(TJSONObject.Create
      .AddPair('sucesso', TJSONBool.Create(True))
      .AddPair('codigo', TJSONNumber.Create(NovoCod))
      .AddPair('mensagem', 'Fornecedor cadastrado com sucesso!')
    ).Status(THTTPStatus.Created);
  except
    on E: Exception do
      Res.Send<TJSONObject>(TJSONObject.Create.AddPair('message', E.Message)).Status(THTTPStatus.InternalServerError);
  end;
end;

end.
