unit UnitDatabase;

interface
uses
  UnitConnection.Model.Interfaces,
  UnitQuery.FireDAC.Model;

type
  TDatabase = class
    class function Query: iQuery;
    class function Connection: iConnection;
    class function QueryFiscal: iQuery;
    class function ConnectionFiscal: iConnection;
  end;

implementation

{ TDatabase }

uses
  UnitConstants,
  UnitFactory.Connection.Firedac,
  UnitConnection.Firedac.Model;

class function TDatabase.Connection: iConnection;
begin
  Result := TConnectionFiredac.New(TConstants.BancoDados);
end;

class function TDatabase.ConnectionFiscal: iConnection;
begin
  Result := TConnectionFiredac.New(TConstants.BancoDadosFiscal);
end;

class function TDatabase.Query: iQuery;
begin
  Result := TFactoryConnectionFiredac.New(TConstants.BancoDados).Query;
end;

class function TDatabase.QueryFiscal: iQuery;
begin
  Result := TFactoryConnectionFiredac.New(TConstants.BancoDadosFiscal).Query;
end;

end.
