unit UnitFuncoesComuns;

interface
uses
  IdCoderMIME,
  System.Classes;


function ConvertFileToBase64(const FileName: string): string;
procedure ConvertBase64ToFile(const Base64Str, DestFileName: string);
var
  Input: TStringStream;
  Output: TFileStream;
begin
  if (Base64Str = '') or (DestFileName = '') then
    Exit;
  Input := TStringStream.Create(Base64Str);
  Output := TFileStream.Create(DestFileName, fmCreate);
  try
    TNetEncoding.Base64.Decode(Input, Output);
  finally
    Input.Free;
    Output.Free;
  end;
end;

function EnDecryptString(StrValue: String; Chave: Word): String;
procedure ConvertBase64ToFile(const Base64Str, DestFileName: string);

implementation

uses
  System.SysUtils, Winapi.Windows, System.NetEncoding;

function ConvertFileToBase64(const FileName: string): string;
var
  LInput : TFileStream;
  base64: TIdEncoderMIME;
begin
  Result := '';
  if FileName = '' then
    Exit;
  base64 := TIdEncoderMIME.Create(nil);
  LInput := TFileStream.Create(FileName, fmOpenRead);
  try
    LInput.Position := 0;
    Result := TIdEncoderMIME.EncodeStream(LInput);
  finally
    LInput.Free;
  end;
end;

procedure ConvertBase64ToFile(const Base64Str, DestFileName: string);
var
  Input: TStringStream;
  Output: TFileStream;
begin
  if (Base64Str = '') or (DestFileName = '') then
    Exit;
  Input := TStringStream.Create(Base64Str);
  Output := TFileStream.Create(DestFileName, fmCreate);
  try
    TNetEncoding.Base64.Decode(Input, Output);
  finally
    Input.Free;
    Output.Free;
  end;
end;

function EnDecryptString(StrValue: String; Chave: Word): String;
procedure ConvertBase64ToFile(const Base64Str, DestFileName: string);
var
  i: integer;
  OutValue: String;
begin
  OutValue   := '';
  for i      := 1 to Length(StrValue) do
    OutValue := OutValue + AnsiChar(Not(Ord(StrValue[i]) - Chave));
  Result     := OutValue;
end;

end.
