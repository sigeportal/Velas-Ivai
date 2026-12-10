unit UnitModelos.Model;

interface

uses
  UnitPortalORM.Model;

type
  [TRecursoServidor('/modelos')]
  [TNomeTabela('MODELOS', 'MOD_CODIGO')]
  TModelos = class(TTabela)
  private
    FCodigo: integer;
    FNome: string;
    FGrupo: integer;
    FSubGrupo: integer;
    FCadastrar: string;
  public
    [TCampo('MOD_CODIGO', 'INTEGER NOT NULL PRIMARY KEY')]
    property Codigo: integer read FCodigo write FCodigo;

    [TCampo('MOD_NOME', 'VARCHAR(50)')]
    property Nome: string read FNome write FNome;

    [TCampo('MOD_GRUPO', 'INTEGER')]
    property Grupo: integer read FGrupo write FGrupo;

    [TCampo('MOD_SUBGRUPO', 'INTEGER')]
    property SubGrupo: integer read FSubGrupo write FSubGrupo;

    [TCampo('MOD_CADASTRAR', 'CHAR(1) DEFAULT ''N''')]
    property Cadastrar: string read FCadastrar write FCadastrar;
  end;

implementation

end.
