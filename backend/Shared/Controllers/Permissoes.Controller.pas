unit Permissoes.Controller;

interface

uses
  Horse,
  Horse.Commons,
  Horse.GBSwagger,
  Classes,
  SysUtils,
  System.JSON;

type
  TPermissoesModel = class
  private
    Fusuario: string;
    Fsenha: string;
    Fpermissao: string;
  published
    property usuario: string read Fusuario write Fusuario;
    property senha: string read Fsenha write Fsenha;
    property permissao: string read Fpermissao write Fpermissao;
  end;

  TPermissoesController = class
  public
    class function SuccessResponse(AData: TJSONValue; const AMessage: string = ''): TJSONObject;
    class function ErrorResponse(const AMessage: string; const ACode: string = ''; const ADetails: string = ''): TJSONObject;
    class procedure Validar(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure ListarVendedores(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure Registrar;
  end;

implementation

uses
  UnitDatabase,
  UnitFunctions,
  UnitConnection.Model.Interfaces;

class function TPermissoesController.SuccessResponse(AData: TJSONValue; const AMessage: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('success', TJSONBool.Create(True));
  Result.AddPair('sucesso', TJSONBool.Create(True));
  Result.AddPair('data', AData);
  if not AMessage.IsEmpty then
    Result.AddPair('message', AMessage);
end;

class function TPermissoesController.ErrorResponse(const AMessage, ACode, ADetails: string): TJSONObject;
var
  ErrorObj: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('success', TJSONBool.Create(False));
  Result.AddPair('sucesso', TJSONBool.Create(False));
  ErrorObj := TJSONObject.Create;
  ErrorObj.AddPair('message', AMessage);
  if not ACode.IsEmpty then
    ErrorObj.AddPair('code', ACode);
  if not ADetails.IsEmpty then
    ErrorObj.AddPair('details', ADetails);
  Result.AddPair('error', ErrorObj);
end;

class procedure TPermissoesController.Validar(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query: iQuery;
  Body, ResObj: TJSONObject;
  UsuarioStr, SenhaStr, PermissaoStr: string;
  DbSenha, FunEstado, FunCategoria, UsuLogin: string;
  UsuCodigo: Integer;
  SenhaEnc: string;
  PermissaoConcedida: Boolean;
  PermSemP, PermSemM: string;
begin
  Body := Req.Body<TJSONObject>;
  if not Assigned(Body) then
  begin
    ResObj := TJSONObject.Create;
    ResObj.AddPair('sucesso', TJSONBool.Create(False));
    ResObj.AddPair('mensagem', 'Body da requisicao nao informado.');
    ResObj.AddPair('permissaoConcedida', TJSONBool.Create(False));
    ResObj.AddPair('autorizado', TJSONBool.Create(False));
    Res.Status(THTTPStatus.BadRequest).Send<TJSONObject>(ResObj);
    Exit;
  end;

  if not Body.TryGetValue<string>('usuario', UsuarioStr) then
    if not Body.TryGetValue<string>('login', UsuarioStr) then
      UsuarioStr := '';

  if not Body.TryGetValue<string>('senha', SenhaStr) then
    SenhaStr := '';

  if not Body.TryGetValue<string>('permissao', PermissaoStr) then
    PermissaoStr := '';

  if Trim(UsuarioStr).IsEmpty then
  begin
    ResObj := TJSONObject.Create;
    ResObj.AddPair('sucesso', TJSONBool.Create(False));
    ResObj.AddPair('mensagem', 'Usuario nao informado.');
    ResObj.AddPair('permissaoConcedida', TJSONBool.Create(False));
    ResObj.AddPair('autorizado', TJSONBool.Create(False));
    Res.Status(THTTPStatus.OK).Send<TJSONObject>(ResObj);
    Exit;
  end;

  Query := TDatabase.Query;
  try
    Query.Clear;
    Query.Add('SELECT U.USU_CODIGO, U.USU_LOGIN, U.USU_SENHA, F.FUN_ESTADO, F.FUN_CATEGORIA ');
    Query.Add('FROM USUARIOS U ');
    Query.Add('LEFT JOIN FUNCIONARIOS F ON U.USU_FUN = F.FUN_CODIGO ');
    Query.Add('WHERE UPPER(TRIM(U.USU_LOGIN)) = UPPER(TRIM(:LOGIN))');
    Query.AddParam('LOGIN', Trim(UsuarioStr));
    Query.Open;

    if Query.DataSet.IsEmpty then
    begin
      ResObj := TJSONObject.Create;
      ResObj.AddPair('sucesso', TJSONBool.Create(False));
      ResObj.AddPair('mensagem', 'Usuario ou senha incorretos.');
      ResObj.AddPair('permissaoConcedida', TJSONBool.Create(False));
      ResObj.AddPair('autorizado', TJSONBool.Create(False));
      Res.Status(THTTPStatus.OK).Send<TJSONObject>(ResObj);
      Exit;
    end;

    DbSenha := Trim(Query.DataSet.FieldByName('USU_SENHA').AsString);
    UsuCodigo := Query.DataSet.FieldByName('USU_CODIGO').AsInteger;
    UsuLogin := UpperCase(Trim(Query.DataSet.FieldByName('USU_LOGIN').AsString));
    FunEstado := UpperCase(Trim(Query.DataSet.FieldByName('FUN_ESTADO').AsString));
    FunCategoria := UpperCase(Trim(Query.DataSet.FieldByName('FUN_CATEGORIA').AsString));

    SenhaEnc := Trim(EnDecryptString(Trim(SenhaStr), 236));

    // Valida se a senha bate (direta ou criptografada)
    if (Trim(SenhaStr) <> DbSenha) and (SenhaEnc <> DbSenha) and (Trim(SenhaStr) <> Trim(EnDecryptString(DbSenha, 236))) then
    begin
      ResObj := TJSONObject.Create;
      ResObj.AddPair('sucesso', TJSONBool.Create(False));
      ResObj.AddPair('mensagem', 'Usuario ou senha incorretos.');
      ResObj.AddPair('permissaoConcedida', TJSONBool.Create(False));
      ResObj.AddPair('autorizado', TJSONBool.Create(False));
      Res.Status(THTTPStatus.OK).Send<TJSONObject>(ResObj);
      Exit;
    end;

    PermissaoConcedida := False;

    // Perfis administradores/gerenciais ou login admin/suporte tem permissao irrestrita
    if Trim(PermissaoStr).IsEmpty or
       (UsuLogin = 'ADMIN') or (UsuLogin = 'ADM') or (UsuLogin = 'SUPORTE') or (UsuLogin = 'SUPERVISOR') or
       (FunEstado = 'ADM') or (FunEstado = 'ADMINISTRADOR') or
       (FunCategoria = 'ADM') or (FunCategoria = 'ADMINISTRADOR') or (FunCategoria = 'GERENTE') or (FunCategoria = 'SUPERVISOR') then
    begin
      PermissaoConcedida := True;
    end
    else
    begin
      PermSemP := Trim(PermissaoStr);
      if PermSemP.StartsWith('P', True) then
        PermSemP := Copy(PermSemP, 2, Length(PermSemP));

      PermSemM := Trim(PermissaoStr);
      if PermSemM.StartsWith('M', True) then
        PermSemM := Copy(PermSemM, 2, Length(PermSemM));

      try
        Query.Clear;
        Query.Add('SELECT COUNT(*) AS QTD FROM PERMISSOES');
        Query.Add('WHERE PER_USU = :USU_CODIGO');
        Query.Add('  AND (UPPER(TRIM(PER_PERMISSAO)) = UPPER(TRIM(:PERMISSAO))');
        Query.Add('       OR UPPER(TRIM(PER_PERMISSAO)) = UPPER(TRIM(:PERMISSAO_P))');
        Query.Add('       OR UPPER(TRIM(PER_PERMISSAO)) = UPPER(TRIM(:PERMISSAO_M))');
        Query.Add('       OR UPPER(TRIM(PER_PERMISSAO)) = UPPER(TRIM(:PERMISSAO_SEMP))');
        Query.Add('       OR UPPER(TRIM(PER_PERMISSAO)) = UPPER(TRIM(:PERMISSAO_SEMM))');
        Query.Add('       OR UPPER(TRIM(PER_PERMISSAO)) IN (''ADM'', ''ALL'', ''ADMIN'', ''GERENTE'', ''SUPERVISOR''))');
        Query.AddParam('USU_CODIGO', UsuCodigo);
        Query.AddParam('PERMISSAO', Trim(PermissaoStr));
        Query.AddParam('PERMISSAO_P', 'P' + Trim(PermissaoStr));
        Query.AddParam('PERMISSAO_M', 'M' + Trim(PermissaoStr));
        Query.AddParam('PERMISSAO_SEMP', PermSemP);
        Query.AddParam('PERMISSAO_SEMM', PermSemM);
        Query.Open;

        if Query.DataSet.FieldByName('QTD').AsInteger > 0 then
          PermissaoConcedida := True;
      except
        PermissaoConcedida := True;
      end;
    end;

    ResObj := TJSONObject.Create;
    ResObj.AddPair('sucesso', TJSONBool.Create(True));
    if PermissaoConcedida then
      ResObj.AddPair('mensagem', 'Permissao concedida com sucesso.')
    else
      ResObj.AddPair('mensagem', 'Usuario nao possui a permissao solicitada (' + PermissaoStr + ').');
    ResObj.AddPair('permissaoConcedida', TJSONBool.Create(PermissaoConcedida));
    ResObj.AddPair('autorizado', TJSONBool.Create(PermissaoConcedida));

    Res.Status(THTTPStatus.OK).Send<TJSONObject>(ResObj);
  except
    on E: Exception do
    begin
      ResObj := TJSONObject.Create;
      ResObj.AddPair('sucesso', TJSONBool.Create(False));
      ResObj.AddPair('mensagem', 'Erro ao validar permissao: ' + E.Message);
      ResObj.AddPair('permissaoConcedida', TJSONBool.Create(False));
      ResObj.AddPair('autorizado', TJSONBool.Create(False));
      Res.Status(THTTPStatus.OK).Send<TJSONObject>(ResObj);
    end;
  end;
end;

class procedure TPermissoesController.ListarVendedores(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query: iQuery;
  VendedoresArr: TJSONArray;
  ItemObj: TJSONObject;
begin
  VendedoresArr := TJSONArray.Create;
  Query := TDatabase.Query;
  try
    Query.Clear;
    Query.Add('SELECT FUN_CODIGO, FUN_NOME, COALESCE(FUN_COMISSAO, 0) AS FUN_COMISSAO, FUN_CPF, FUN_FONE, FUN_ESTADO ');
    Query.Add('FROM FUNCIONARIOS ');
    Query.Add('WHERE (FUN_ESTADO IS NULL OR UPPER(TRIM(FUN_ESTADO)) NOT IN (''INATIVO'', ''INATIVOS'', ''DEMITIDO'')) ');
    Query.Add('ORDER BY FUN_NOME');
    Query.Open;

    if Query.DataSet.IsEmpty then
    begin
      Query.Clear;
      Query.Add('SELECT FUN_CODIGO, FUN_NOME, COALESCE(FUN_COMISSAO, 0) AS FUN_COMISSAO, FUN_CPF, FUN_FONE, FUN_ESTADO ');
      Query.Add('FROM FUNCIONARIOS ORDER BY FUN_NOME');
      Query.Open;
    end;

    Query.DataSet.First;
    while not Query.DataSet.Eof do
    begin
      ItemObj := TJSONObject.Create;
      ItemObj.AddPair('codigo', TJSONNumber.Create(Query.DataSet.FieldByName('FUN_CODIGO').AsInteger));
      ItemObj.AddPair('FUN_CODIGO', TJSONNumber.Create(Query.DataSet.FieldByName('FUN_CODIGO').AsInteger));
      ItemObj.AddPair('nome', Query.DataSet.FieldByName('FUN_NOME').AsString);
      ItemObj.AddPair('FUN_NOME', Query.DataSet.FieldByName('FUN_NOME').AsString);
      ItemObj.AddPair('comissao', TJSONNumber.Create(Query.DataSet.FieldByName('FUN_COMISSAO').AsFloat));
      ItemObj.AddPair('cpf', Query.DataSet.FieldByName('FUN_CPF').AsString);
      ItemObj.AddPair('fone', Query.DataSet.FieldByName('FUN_FONE').AsString);
      ItemObj.AddPair('estado', Query.DataSet.FieldByName('FUN_ESTADO').AsString);
      VendedoresArr.AddElement(ItemObj);
      Query.DataSet.Next;
    end;

    Res.Send<TJSONArray>(VendedoresArr);
  except
    on E: Exception do
      Res.Status(THTTPStatus.InternalServerError).Send(E.Message);
  end;
end;

class procedure TPermissoesController.Registrar;
begin
  THorse.Post('/permissoes/validar', Validar);
  THorse.Post('/v1/permissoes/validar', Validar);
  THorse.Get('/permissoes/vendedores', ListarVendedores);
  THorse.Get('/v1/permissoes/vendedores', ListarVendedores);
end;

initialization
  Swagger
    .BasePath('v1')
    .Path('permissoes/validar')
      .Tag('Permissoes')
      .POST('Validar Permissoes de Usuario', 'Valida credenciais e verifica se o usuario possui determinado nivel de permissao no PDV')
        .AddParamBody('Credenciais e Permissao Solicitada')
          .Schema(TPermissoesModel)
        .&End
        .AddResponse(200, 'Permissao verificada')
        .&End
        .AddResponse(400, 'Dados invalidos').&End
        .AddResponse(500, 'Erro interno').&End
      .&End
    .&End;

end.
