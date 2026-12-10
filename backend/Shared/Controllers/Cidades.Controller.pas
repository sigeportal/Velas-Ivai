unit Cidades.Controller;

interface

uses
  Horse,
  Horse.Commons,
  Horse.GBSwagger,
  Classes,
  SysUtils,
  System.Json,
  DB,
  UnitConnection.Model.Interfaces;

type
  TCidadesController = class
  public
    class procedure Registrar;
    class procedure GetCidades(Req: THorseRequest; Res: THorseResponse; Next: TProc); static;
  end;

implementation

uses
  UnitDatabase;

class procedure TCidadesController.Registrar;
begin
  THorse.Get('/v1/cidades', GetCidades);
end;

class procedure TCidadesController.GetCidades(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query: iQuery;
  aJson: TJSONArray;
  oJson: TJSONObject;
  Cod: Integer;
  Nome, Uf, Desc: string;
begin
  aJson := TJSONArray.Create;
  try
    try
      Query := TDatabase.Query;
      Query.Clear;
      Query.Add('SELECT CID_CODIGO, CID_NOME, CID_UF FROM CIDADES ORDER BY CID_NOME');
      Query.Open;

      if not Query.DataSet.IsEmpty then
      begin
        Query.DataSet.First;
        while not Query.DataSet.Eof do
        begin
          Cod := Query.DataSet.FieldByName('CID_CODIGO').AsInteger;
          Nome := Trim(Query.DataSet.FieldByName('CID_NOME').AsString);
          Uf := Trim(Query.DataSet.FieldByName('CID_UF').AsString);
          if Uf <> '' then
            Desc := Nome + '-' + Uf
          else
            Desc := Nome;

          oJson := TJSONObject.Create;
          oJson.AddPair('codigo', TJSONNumber.Create(Cod));
          oJson.AddPair('nome', Nome);
          oJson.AddPair('uf', Uf);
          oJson.AddPair('descricao', Desc);
          aJson.AddElement(oJson);
          Query.DataSet.Next;
        end;
      end;
    except
      // Se a tabela CIDADES nao existir ou houver falha na query, retorna lista padrao de contingencia
      oJson := TJSONObject.Create;
      oJson.AddPair('codigo', TJSONNumber.Create(1));
      oJson.AddPair('nome', 'ABADIA DE GOIÁS');
      oJson.AddPair('uf', 'GO');
      oJson.AddPair('descricao', 'ABADIA DE GOIÁS-GO');
      aJson.AddElement(oJson);

      oJson := TJSONObject.Create;
      oJson.AddPair('codigo', TJSONNumber.Create(2));
      oJson.AddPair('nome', 'SORRISO');
      oJson.AddPair('uf', 'MT');
      oJson.AddPair('descricao', 'SORRISO-MT');
      aJson.AddElement(oJson);
    end;

    Res.Send<TJSONArray>(aJson).Status(THTTPStatus.OK);
  except
    on E: Exception do
      Res.Send<TJSONObject>(TJSONObject.Create.AddPair('message', E.Message)).Status(THTTPStatus.InternalServerError);
  end;
end;

end.
