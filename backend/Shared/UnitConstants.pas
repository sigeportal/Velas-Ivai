unit UnitConstants;

interface
uses IniFiles;

type
  TConstants = class
    class function BuscaArquivoIni: string;
    class procedure GravaArquivoIni(CaminhoBD: string);
    class function BancoDados: string;

    class function BuscaArquivoIniFiscal: string;
    class procedure GravaArquivoIniFiscal(CaminhoBDFiscal: string);
    class function BancoDadosFiscal: string;
  public
    destructor Destroy; override;
  end;

implementation

uses
  System.SysUtils;

{ TConstants }

class function TConstants.BancoDados: string;
var Ini: TIniFile;
    CaminhoBancoDados: string;
begin
  CaminhoBancoDados := BuscaArquivoIni;
  Result := CaminhoBancoDados;
  GravaArquivoIni(CaminhoBancoDados);
end;

class function TConstants.BancoDadosFiscal: string;
var CaminhoBancoFiscal: string;
begin
  CaminhoBancoFiscal := BuscaArquivoIniFiscal;
  Result := CaminhoBancoFiscal;
  GravaArquivoIniFiscal(CaminhoBancoFiscal);
end;

class function TConstants.BuscaArquivoIni: string;
var Ini: TIniFile;
begin
  Ini := TIniFile.Create(ChangeFileExt(ParamStr(0), '.ini'));
  try
    Result := Ini.ReadString('CONEXAO', 'DB', 'PRINCIPAL.FDB');
  finally
    Ini.Free;
  end;
end;

class function TConstants.BuscaArquivoIniFiscal: string;
var Ini: TIniFile;
begin
  Ini := TIniFile.Create(ChangeFileExt(ParamStr(0), '.ini'));
  try
    Result := Ini.ReadString('CONEXAO', 'DB_FISCAL', 'FISCAL.FDB');
  finally
    Ini.Free;
  end;
end;

destructor TConstants.Destroy;
var Ini: TIniFile;
begin

  inherited;
end;

class procedure TConstants.GravaArquivoIni(CaminhoBD: string);
var Ini: TIniFile;
begin
  Ini := TIniFile.Create(ChangeFileExt(ParamStr(0), '.ini'));
  try
    Ini.WriteString('CONEXAO', 'DB', CaminhoBD);
  finally
    Ini.Free;
  end;
end;

class procedure TConstants.GravaArquivoIniFiscal(CaminhoBDFiscal: string);
var Ini: TIniFile;
begin
  Ini := TIniFile.Create(ChangeFileExt(ParamStr(0), '.ini'));
  try
    Ini.WriteString('CONEXAO', 'DB_FISCAL', CaminhoBDFiscal);
  finally
    Ini.Free;
  end;
end;

end.
