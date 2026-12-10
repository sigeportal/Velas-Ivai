unit Produtos.Controller;

interface

uses
  Horse,
  Horse.Commons,
  Horse.GBSwagger,
  Classes,
  SysUtils,
  System.Json,
  DB,
  UnitConnection.Model.Interfaces,
  DataSet.Serialize, 
  UnitNiveis.Model, 
  System.Generics.Collections;

type
  TProdutosController = class
  public
    class procedure Registrar;
    class procedure Get(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure GetProdutoPorCodigo(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure GetCategorias(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure GetFotoProduto(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure PostFotoProduto(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure GetFotoCategoria(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure GetGradesProduto(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class procedure GetGradeProduto(Req: THorseRequest; Res: THorseResponse; Next: TProc);
    class function BuscaNiveisProduto(CodPro: integer): TJsonArray; static;
    class procedure GetNiveisProduto(Req: THorseRequest; Res: THorseResponse; Next: TProc); static;
    class procedure Post(Req: THorseRequest; Res: THorseResponse); static;
    class procedure Put(Req: THorseRequest; Res: THorseResponse); static;
    class procedure SalvarCadastroRapido(Req: THorseRequest; Res: THorseResponse); static;
  end;

implementation

uses 
  UnitFuncoesComuns,
  UnitFunctions, 
  UnitTabela.Helpers,
  UnitDatabase,
  UnitProdutos.Model, UnitGrades.Model, UnitConstants;

var
  TabelaGradesVerificada: Boolean = False;

function TemDigito(const ATexto: string): Boolean;
var
  i: Integer;
begin
  for i := 1 to Length(ATexto) do
    if (ATexto[i] >= '0') and (ATexto[i] <= '9') then
      Exit(True);
  Result := False;
end;

function RemoverAcentosUpper(const ATexto: string): string;
const
  ComAcento = 'áàâãéêíóôõúüçÁÀÂÃÉÊÍÓÔÕÚÜÇ';
  SemAcento = 'aaaaeeiooouucAAAAEEIOOOUUC';
var
  i, p: Integer;
  c: Char;
begin
  Result := '';
  for i := 1 to Length(ATexto) do
  begin
    c := ATexto[i];
    p := Pos(c, ComAcento);
    if p > 0 then
      Result := Result + SemAcento[p]
    else
      Result := Result + c;
  end;
  Result := UpperCase(Result);
end;

function SqlCampoSemAcento(const AColuna: string): string;
const
  Origem  = 'ÁÀÂÃÉÊÍÓÔÕÚÜÇáàâãéêíóôõúüç';
  Destino = 'AAAAEEIOOOUUCAAAAEEIOOOUUC';
var
  i: Integer;
begin
  Result := 'UPPER(COALESCE(' + AColuna + ', ''''))';
  for i := 1 to Length(Origem) do
    Result := Format('REPLACE(%s, ''%s'', ''%s'')', [Result, Origem[i], Destino[i]]);
end;

class procedure TProdutosController.Get(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query    : iQuery;
  Categoria: integer;
  Grupo    : integer;
  Busca: string;
  FiltroEstoque: string;
  aJson    : TJSONArray;
  oJson    : TJSONObject;
  Grades: TGrades;
  Condicoes: TStringList;
  ParamNomes, ParamValores: TStringList;
  Tokens: TArray<string>;
  Token, TermoLimpo, LikeTermo, LikeBruto, Pfx: string;
  CampoTextoSQL, SubCondicao: string;
  i, TokenIdx, CodExato, CodToken: Integer;
  Limite: Integer;
  Pagina: Integer;
  Pular: Integer;
  WhereClause: string;
  BuscarMatchGrade: Boolean;
begin
  if not TabelaGradesVerificada then
  begin
    Grades := TGrades.Create(TDatabase.Connection);
    try
      Grades.CriaTabela;
      TabelaGradesVerificada := True;
    finally
      Grades.DisposeOf;
    end;
  end;

  Condicoes := TStringList.Create;
  ParamNomes := TStringList.Create;
  ParamValores := TStringList.Create;
  try
    Limite := 15;
    Pagina := 1;
    
    if Req.Query.ContainsKey('limit') then
      Limite := StrToIntDef(Req.Query.Items['limit'], 15);
    if Req.Query.ContainsKey('page') then
      Pagina := StrToIntDef(Req.Query.Items['page'], 1);
    
    if Pagina < 1 then
      Pagina := 1;
    Pular := (Pagina - 1) * Limite;
    
    Query := TDatabase.Query;
    aJson := TJSONArray.Create;
    Query.Clear;
    Busca := '';
    if Req.Query.ContainsKey('busca') then
      Busca := Trim(Req.Query.Items['busca']);
    FiltroEstoque := '';
    if Req.Query.ContainsKey('filtro_estoque') then
      FiltroEstoque := LowerCase(Trim(Req.Query.Items['filtro_estoque']));

    BuscarMatchGrade := (Busca <> '') and (Pos(' ', Busca) = 0) and TemDigito(Busca);

    if Limite > 0 then
      Query.Add(Format('SELECT FIRST %d SKIP %d', [Limite, Pular]))
    else
      Query.Add('SELECT');

    Query.Add('  P.PRO_CODIGO, COALESCE(P.PRO_NOME, '''') PRO_NOME, COALESCE(P.PRO_CODBARRA, '''') PRO_CODBARRA,');
    Query.Add('  COALESCE(P.PRO_VALORV, 0) PRO_VALORV, COALESCE(P.PRO_VALORC, 0) PRO_VALORC,');
    Query.Add('  COALESCE(P.PRO_VALORCM, 0) PRO_VALORCM, COALESCE(P.PRO_VALORL, 0) PRO_VALORL,');
    Query.Add('  COALESCE(P.PRO_VALORF, 0) PRO_VALORF, COALESCE(P.PRO_VALORS, 0) PRO_VALORS,');
    Query.Add('  COALESCE(P.PRO_VALOR_DINHEIRO, 0) PRO_VALOR_DINHEIRO, COALESCE(P.PRO_VALORV_PRAZO, 0) PRO_VALORV_PRAZO,');
    Query.Add('  COALESCE(P.PRO_VALORP, 0) PRO_VALORP, COALESCE(P.PRO_QUANTIDADE, 0) PRO_QUANTIDADE,');
    Query.Add('  COALESCE(P.PRO_QUANTIDADEM, 0) PRO_QUANTIDADEM, COALESCE(P.PRO_QUANTIDADEF, 0) PRO_QUANTIDADEF,');
    Query.Add('  COALESCE(P.PRO_EMBALAGEM, ''UN'') PRO_EMBALAGEM, COALESCE(P.PRO_ESTADO, ''ATIVO'') PRO_ESTADO,');
    Query.Add('  COALESCE(P.PRO_GRU, 0) PRO_GRU, COALESCE(P.PRO_GRUPO1, 0) PRO_GRUPO1,');
    Query.Add('  COALESCE(P.PRO_MODELO, 0) PRO_MODELO, COALESCE(P.PRO_MARCA, '''') PRO_MARCA,');
    Query.Add('  COALESCE(P.PRO_COLECAO, '''') PRO_COLECAO, COALESCE(P.PRO_REFERENCIA, '''') PRO_REFERENCIA,');
    Query.Add('  COALESCE(P.PRO_DESCRICAO, '''') PRO_DESCRICAO, COALESCE(P.PRO_COMO_EH_VENDIDO, ''UNIDADE'') PRO_COMO_EH_VENDIDO,');
    Query.Add('  COALESCE(P.PRO_FABRICANTE, '''') PRO_FABRICANTE, COALESCE(P.PRO_LOCAL, '''') PRO_LOCAL,');
    Query.Add('  COALESCE(P.PRO_BALANCA, ''N'') PRO_BALANCA, COALESCE(P.PRO_DIAS_VALIDADE, 0) PRO_DIAS_VALIDADE,');
    Query.Add('  COALESCE(P.PRO_EST, 0) PRO_EST, COALESCE(P.PRO_FOR, 1) PRO_FOR, COALESCE(P.PRO_TOTALIZADOR, 0) PRO_TOTALIZADOR,');
    Query.Add('  COALESCE(P.PRO_NCM, '''') PRO_NCM, COALESCE(P.PRO_CFOP, '''') PRO_CFOP,');
    Query.Add('  COALESCE(P.PRO_CEST, '''') PRO_CEST, COALESCE(P.PRO_GTIN, '''') PRO_GTIN, COALESCE(P.PRO_ABC, '''') PRO_ABC,');
    Query.Add('  COALESCE(G.GRU_G1, 0) GRU_G1, COALESCE(G1.G1_NOME, '''') G1_NOME,');
    Query.Add('  COALESCE((SELECT FIRST 1 GR.GRA_CODIGO FROM GRADES GR WHERE GR.GRA_PRO = P.PRO_CODIGO), 0) GRA_CODIGO');

    if BuscarMatchGrade then
    begin
      Query.Add('  , (SELECT FIRST 1 GR.GRA_CODIGO FROM GRADES GR WHERE GR.GRA_PRO = P.PRO_CODIGO AND GR.GRA_CODBARRA = :BUSCA_EXATA_1) GRA_CODIGO_MATCH');
      Query.Add('  , (SELECT FIRST 1 GR.GRA_CODBARRA FROM GRADES GR WHERE GR.GRA_PRO = P.PRO_CODIGO AND GR.GRA_CODBARRA = :BUSCA_EXATA_2) GRA_CODBARRA_MATCH');
      Query.Add('  , (SELECT FIRST 1 T.TAM_SIGLA FROM GRADES GR LEFT JOIN TAMANHOS T ON T.TAM_CODIGO = GR.GRA_TAM WHERE GR.GRA_PRO = P.PRO_CODIGO AND GR.GRA_CODBARRA = :BUSCA_EXATA_3) GRA_TAM_SIGLA_MATCH');
      Query.Add('  , (SELECT FIRST 1 GR.GRA_VALOR FROM GRADES GR WHERE GR.GRA_PRO = P.PRO_CODIGO AND GR.GRA_CODBARRA = :BUSCA_EXATA_4) GRA_VALOR_MATCH');
      ParamNomes.Add('BUSCA_EXATA_1'); ParamValores.Add(Busca);
      ParamNomes.Add('BUSCA_EXATA_2'); ParamValores.Add(Busca);
      ParamNomes.Add('BUSCA_EXATA_3'); ParamValores.Add(Busca);
      ParamNomes.Add('BUSCA_EXATA_4'); ParamValores.Add(Busca);
    end;

    Query.Add('FROM PRODUTOS P LEFT JOIN GRUPOS G ON P.PRO_GRU = G.GRU_CODIGO LEFT JOIN GRUPO_1 G1 ON G1.G1_CODIGO = G.GRU_G1');
    
    CodExato := StrToIntDef(Busca, 0);
    if Busca <> '' then
    begin
      CampoTextoSQL := '';
      Tokens := Busca.Split([' ']);
      TokenIdx := 0;
      for i := Low(Tokens) to High(Tokens) do
      begin
        Token := Trim(Tokens[i]);
        if Token = '' then Continue;

        TermoLimpo := RemoverAcentosUpper(Token);
        LikeTermo := '%' + TermoLimpo + '%';
        LikeBruto := '%' + UpperCase(Token) + '%';
        Pfx := 'T' + IntToStr(TokenIdx);
        CodToken := StrToIntDef(Token, 0);

        if CodToken > 0 then
        begin
          SubCondicao :=
            'P.PRO_CODIGO = :' + Pfx + '_NUM OR ' +
            'UPPER(COALESCE(P.PRO_CODBARRA, '''')) LIKE :' + Pfx + '_BAR OR ' +
            'CAST(P.PRO_CODIGO AS VARCHAR(20)) LIKE :' + Pfx + '_COD OR ' +
            'UPPER(COALESCE(P.PRO_NOME, '''')) LIKE :' + Pfx + '_BAR OR ' +
            'EXISTS (SELECT 1 FROM GRADES GR WHERE GR.GRA_PRO = P.PRO_CODIGO AND UPPER(COALESCE(GR.GRA_CODBARRA, '''')) LIKE :' + Pfx + '_GRA)';
          ParamNomes.Add(Pfx + '_NUM'); ParamValores.Add(IntToStr(CodToken));
          ParamNomes.Add(Pfx + '_BAR'); ParamValores.Add(LikeBruto);
          ParamNomes.Add(Pfx + '_COD'); ParamValores.Add(LikeBruto);
          ParamNomes.Add(Pfx + '_GRA'); ParamValores.Add(LikeBruto);
        end
        else
        begin
          if CampoTextoSQL = '' then
            CampoTextoSQL := SqlCampoSemAcento('CAST(COALESCE(P.PRO_NOME, '''') || '' '' || COALESCE(P.PRO_REFERENCIA, '''') || '' '' || COALESCE(P.PRO_MARCA, '''') || '' '' || COALESCE(G1.G1_NOME, '''') AS VARCHAR(350))');

          SubCondicao :=
            CampoTextoSQL + ' LIKE :' + Pfx + '_TXT OR ' +
            'UPPER(COALESCE(P.PRO_CODBARRA, '''')) LIKE :' + Pfx + '_BAR OR ' +
            'CAST(P.PRO_CODIGO AS VARCHAR(20)) LIKE :' + Pfx + '_COD';
          ParamNomes.Add(Pfx + '_TXT'); ParamValores.Add(LikeTermo);
          ParamNomes.Add(Pfx + '_BAR'); ParamValores.Add(LikeBruto);
          ParamNomes.Add(Pfx + '_COD'); ParamValores.Add(LikeBruto);

          if TemDigito(Token) then
          begin
            SubCondicao := SubCondicao +
              ' OR EXISTS (SELECT 1 FROM GRADES GR WHERE GR.GRA_PRO = P.PRO_CODIGO AND UPPER(COALESCE(GR.GRA_CODBARRA, '''')) LIKE :' + Pfx + '_GRA)';
            ParamNomes.Add(Pfx + '_GRA'); ParamValores.Add(LikeBruto);
          end;
        end;

        Condicoes.Add('(' + SubCondicao + ')');
        Inc(TokenIdx);
      end;
    end;
    
    if Req.Query.ContainsKey('categoria') then
    begin
      Categoria := StrToIntDef(Req.Query.Items['categoria'], 0);
      if Categoria > 0 then
      begin
        Condicoes.Add('P.PRO_GRU = :CATEGORIA');
        ParamNomes.Add('CATEGORIA'); ParamValores.Add(IntToStr(Categoria));
      end;
    end
    else if Req.Query.ContainsKey('grupo') then
    begin
      Grupo := StrToIntDef(Req.Query.Items['grupo'], 0);
      if Grupo > 0 then
      begin
        Condicoes.Add('P.PRO_GRU = :GRUPO');
        ParamNomes.Add('GRUPO'); ParamValores.Add(IntToStr(Grupo));
      end;
    end;

    if FiltroEstoque = 'sem_estoque' then
      Condicoes.Add('COALESCE(P.PRO_QUANTIDADE, 0) <= 0')
    else if FiltroEstoque = 'quase_acabando' then
      Condicoes.Add('COALESCE(P.PRO_QUANTIDADE, 0) > 0 AND COALESCE(P.PRO_QUANTIDADE, 0) <= CASE WHEN COALESCE(P.PRO_QUANTIDADEM, 0) > 0 THEN P.PRO_QUANTIDADEM ELSE 5 END');

    WhereClause := '';
    if Condicoes.Count > 0 then
      WhereClause := ' WHERE ' + String.Join(' AND ', Condicoes.ToStringArray);

    Query.Add(WhereClause);
    if CodExato > 0 then
      Query.Add(Format('ORDER BY CASE WHEN P.PRO_CODIGO = %d THEN 0 ELSE 1 END, P.PRO_NOME', [CodExato]))
    else
      Query.Add('ORDER BY P.PRO_NOME');

    for i := 0 to ParamNomes.Count - 1 do
    begin
      if (ParamNomes[i] = 'CATEGORIA') or (ParamNomes[i] = 'GRUPO') or ParamNomes[i].EndsWith('_NUM') then
        Query.AddParam(ParamNomes[i], StrToIntDef(ParamValores[i], 0))
      else
        Query.AddParam(ParamNomes[i], ParamValores[i]);
    end;

    Query.Open;

    if not Query.DataSet.IsEmpty then
    begin
      Query.DataSet.First;
      while not Query.DataSet.Eof do
      begin
        oJson := TJSONObject.Create;
        oJson.AddPair('codigo', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_CODIGO').AsInteger));
        oJson.AddPair('nome', Query.DataSet.FieldByName('PRO_NOME').AsString);
        oJson.AddPair('codbarra', Query.DataSet.FieldByName('PRO_CODBARRA').AsString);
        oJson.AddPair('valor', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_VALORV').AsFloat));
        oJson.AddPair('valorv', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_VALORV').AsFloat));
        oJson.AddPair('valorc', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_VALORC').AsFloat));
        oJson.AddPair('valorcm', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_VALORCM').AsFloat));
        oJson.AddPair('valorl', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_VALORL').AsFloat));
        oJson.AddPair('valorf', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_VALORF').AsFloat));
        oJson.AddPair('valors', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_VALORS').AsFloat));
        oJson.AddPair('valor_dinheiro', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_VALOR_DINHEIRO').AsFloat));
        oJson.AddPair('valorv_prazo', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_VALORV_PRAZO').AsFloat));
        oJson.AddPair('valorp', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_VALORP').AsFloat));
        oJson.AddPair('quantidade', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_QUANTIDADE').AsFloat));
        oJson.AddPair('quantidadem', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_QUANTIDADEM').AsInteger));
        oJson.AddPair('quantidadef', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_QUANTIDADEF').AsFloat));
        oJson.AddPair('embalagem', Query.DataSet.FieldByName('PRO_EMBALAGEM').AsString);
        oJson.AddPair('estado', Query.DataSet.FieldByName('PRO_ESTADO').AsString);
        oJson.AddPair('gru', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_GRU').AsInteger));
        oJson.AddPair('categoria', TJSONNumber.Create(Query.DataSet.FieldByName('GRU_G1').AsInteger));
        oJson.AddPair('grade', TJSONNumber.Create(Query.DataSet.FieldByName('GRA_CODIGO').AsInteger));
        oJson.AddPair('grupo', TJSONNumber.Create(Query.DataSet.FieldByName('GRU_G1').AsInteger));
        oJson.AddPair('grupo1', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_GRUPO1').AsInteger));
        oJson.AddPair('g1_nome', Query.DataSet.FieldByName('G1_NOME').AsString);
        oJson.AddPair('modelo', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_MODELO').AsInteger));
        oJson.AddPair('marca', Query.DataSet.FieldByName('PRO_MARCA').AsString);
        oJson.AddPair('colecao', Query.DataSet.FieldByName('PRO_COLECAO').AsString);
        oJson.AddPair('referencia', Query.DataSet.FieldByName('PRO_REFERENCIA').AsString);
        oJson.AddPair('descricao', Query.DataSet.FieldByName('PRO_DESCRICAO').AsString);
        oJson.AddPair('como_eh_vendido', Query.DataSet.FieldByName('PRO_COMO_EH_VENDIDO').AsString);
        oJson.AddPair('fabricante', Query.DataSet.FieldByName('PRO_FABRICANTE').AsString);
        oJson.AddPair('local', Query.DataSet.FieldByName('PRO_LOCAL').AsString);
        oJson.AddPair('balanca', Query.DataSet.FieldByName('PRO_BALANCA').AsString);
        oJson.AddPair('dias_validade', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_DIAS_VALIDADE').AsInteger));
        oJson.AddPair('est', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_EST').AsInteger));
        oJson.AddPair('pro_for', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_FOR').AsInteger));
        oJson.AddPair('codTotalizador', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_TOTALIZADOR').AsInteger));
        oJson.AddPair('ncm', Query.DataSet.FieldByName('PRO_NCM').AsString);
        oJson.AddPair('cfop', Query.DataSet.FieldByName('PRO_CFOP').AsString);
        oJson.AddPair('pro_cfop', Query.DataSet.FieldByName('PRO_CFOP').AsString);
        oJson.AddPair('PRO_CFOP', Query.DataSet.FieldByName('PRO_CFOP').AsString);
        oJson.AddPair('cest', Query.DataSet.FieldByName('PRO_CEST').AsString);
        oJson.AddPair('gtin', Query.DataSet.FieldByName('PRO_GTIN').AsString);
        oJson.AddPair('abc', Query.DataSet.FieldByName('PRO_ABC').AsString);
        oJson.AddPair('qtd_vendida', TJSONNumber.Create(0));
        oJson.AddPair('PRO_COD_FISCAL', TJSONNumber.Create(0));
        oJson.AddPair('PRO_FISCAL_GERAR', '');
        oJson.AddPair('PRO_EMITIR_NEGATIVO', '');

        if (Query.DataSet.FindField('GRA_CODIGO_MATCH') <> nil) and (not Query.DataSet.FieldByName('GRA_CODIGO_MATCH').IsNull) then
        begin
          oJson.AddPair('gra_codigo_match', TJSONNumber.Create(Query.DataSet.FieldByName('GRA_CODIGO_MATCH').AsInteger));
          oJson.AddPair('gra_codbarra_match', Query.DataSet.FieldByName('GRA_CODBARRA_MATCH').AsString);
          oJson.AddPair('gra_tam_sigla_match', Query.DataSet.FieldByName('GRA_TAM_SIGLA_MATCH').AsString);
          oJson.AddPair('gra_valor_match', TJSONNumber.Create(Query.DataSet.FieldByName('GRA_VALOR_MATCH').AsFloat));
        end;

        aJson.AddElement(oJson);
        Query.DataSet.Next;
      end;
      Res.Send<TJSONArray>(aJson);
    end
    else
      Res.Send<TJSONArray>(aJson);
  finally
    Condicoes.Free;
    ParamNomes.Free;
    ParamValores.Free;
  end;
end;

class procedure TProdutosController.GetCategorias(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query: iQuery;
  aJson: TJSONArray;
  oJson: TJSONObject;
begin
  Query := TDatabase.Query;
  Query.Clear;
  Query.Add('SELECT G1_CODIGO, G1_NOME FROM GRUPO_1 ORDER BY G1_NOME');
  Query.Open;
  aJson := TJSONArray.Create;
  Query.DataSet.First;
  while not Query.DataSet.Eof do
  begin
    oJson := TJSONObject.Create;
    oJson.AddPair('codigo', TJSONNumber.Create(Query.DataSet.FieldByName('G1_CODIGO').AsInteger));
    oJson.AddPair('nome', Query.DataSet.FieldByName('G1_NOME').AsString);
    aJson.AddElement(oJson);
    Query.DataSet.Next;
  end;
  Res.Send<TJSONArray>(aJson);
end;

class procedure TProdutosController.GetFotoCategoria(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query: iQuery;
  Codigo: Integer;
  Stream: TMemoryStream;
begin
  Codigo := Req.Params.Items['codigo'].ToInteger;
  Query := TDatabase.Query;
  Query.Clear;
  Query.Add('SELECT G1_FOTO FROM GRUPO_1 WHERE G1_CODIGO = :CODIGO');
  Query.AddParam('CODIGO', Codigo);
  Query.Open;
  if not Query.DataSet.IsEmpty then
  begin
    Stream := TMemoryStream.Create;
    try
      TBlobField(Query.DataSet.FieldByName('G1_FOTO')).SaveToStream(Stream);
      Stream.Position := 0;
      Res.Send<TStream>(Stream).ContentType('image/jpeg');
    except
      Stream.Free;
      Res.Status(THTTPStatus.NotFound);
    end;
  end
  else
    Res.Status(THTTPStatus.NotFound);
end;

class procedure TProdutosController.GetFotoProduto(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query: iQuery;
  Codigo: Integer;
  Stream: TMemoryStream;
begin
  Codigo := Req.Params.Items['codigo'].ToInteger;
  Query := TDatabase.Query;
  Query.Clear;
  Query.Add('SELECT PRO_FOTO FROM PRODUTOS WHERE PRO_CODIGO = :CODIGO');
  Query.AddParam('CODIGO', Codigo);
  Query.Open;
  if not Query.DataSet.IsEmpty then
  begin
    Stream := TMemoryStream.Create;
    try
      TBlobField(Query.DataSet.FieldByName('PRO_FOTO')).SaveToStream(Stream);
      Stream.Position := 0;
      Res.Send<TStream>(Stream).ContentType('image/jpeg');
    except
      Stream.Free;
      Res.Status(THTTPStatus.NotFound);
    end;
  end
  else
    Res.Status(THTTPStatus.NotFound);
end;

class procedure TProdutosController.PostFotoProduto(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Codigo: Integer;
begin
  Codigo := Req.Params.Items['codigo'].ToInteger;
  Res.Send<TJSONObject>(TJSONObject.Create.AddPair('message', 'Foto atualizada')).Status(THTTPStatus.OK);
end;

class procedure TProdutosController.GetGradesProduto(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query: iQuery;
  Codigo: Integer;
  aJson: TJSONArray;
  oJson: TJSONObject;
begin
  Codigo := Req.Params.Items['codigo'].ToInteger;
  Query := TDatabase.Query;
  Query.Clear;
  Query.Add('SELECT G.GRA_CODIGO, G.GRA_VALOR, G.GRA_VALOR_DINHEIRO, G.GRA_VALOR_PRAZO, T.TAM_SIGLA ');
  Query.Add('FROM GRADES G ');
  Query.Add('LEFT JOIN TAMANHO T ON T.TAM_CODIGO = G.GRA_TAM ');
  Query.Add('WHERE G.GRA_PRO = :CODIGO ');
  Query.Add('ORDER BY G.GRA_CODIGO');
  Query.AddParam('CODIGO', Codigo);
  Query.Open;
  aJson := TJSONArray.Create;
  Query.DataSet.First;
  while not Query.DataSet.Eof do
  begin
    oJson := TJSONObject.Create;
    oJson.AddPair('codigo', TJSONNumber.Create(Query.DataSet.FieldByName('GRA_CODIGO').AsInteger));
    oJson.AddPair('valor', TJSONNumber.Create(Query.DataSet.FieldByName('GRA_VALOR').AsCurrency));
    oJson.AddPair('valor_dinheiro', TJSONNumber.Create(Query.DataSet.FieldByName('GRA_VALOR_DINHEIRO').AsCurrency));
    oJson.AddPair('valor_prazo', TJSONNumber.Create(Query.DataSet.FieldByName('GRA_VALOR_PRAZO').AsCurrency));
    oJson.AddPair('tamanho', Query.DataSet.FieldByName('TAM_SIGLA').AsString);
    aJson.AddElement(oJson);
    Query.DataSet.Next;
  end;
  Res.Send<TJSONArray>(aJson);
end;

class procedure TProdutosController.GetGradeProduto(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query: iQuery;
  Produto: Integer;
  Tamanho: string;
  aJson: TJSONArray;
  oJson: TJSONObject;
begin
  Produto := Req.Params.Items['codigo'].ToInteger;
  Tamanho := Req.Params.Items['tamanho'];
  Query := TDatabase.Query;
  Query.Clear;
  Query.Add('SELECT G.GRA_CODIGO, G.GRA_VALOR, G.GRA_VALOR_DINHEIRO, G.GRA_VALOR_PRAZO, T.TAM_SIGLA ');
  Query.Add('FROM GRADES G ');
  Query.Add('LEFT JOIN TAMANHO T ON T.TAM_CODIGO = G.GRA_TAM ');
  Query.Add('WHERE G.GRA_PRO = :PRODUTO AND UPPER(T.TAM_SIGLA) = :TAMANHO ');
  Query.Add('ORDER BY G.GRA_CODIGO');
  Query.AddParam('PRODUTO', Produto);
  Query.AddParam('TAMANHO', UpperCase(Tamanho));
  Query.Open;
  aJson := TJSONArray.Create;
  Query.DataSet.First;
  while not Query.DataSet.Eof do
  begin
    oJson := TJSONObject.Create;
    oJson.AddPair('codigo', TJSONNumber.Create(Query.DataSet.FieldByName('GRA_CODIGO').AsInteger));
    oJson.AddPair('valor', TJSONNumber.Create(Query.DataSet.FieldByName('GRA_VALOR').AsCurrency));
    oJson.AddPair('valor_dinheiro', TJSONNumber.Create(Query.DataSet.FieldByName('GRA_VALOR_DINHEIRO').AsCurrency));
    oJson.AddPair('valor_prazo', TJSONNumber.Create(Query.DataSet.FieldByName('GRA_VALOR_PRAZO').AsCurrency));
    oJson.AddPair('tamanho', Query.DataSet.FieldByName('TAM_SIGLA').AsString);
    aJson.AddElement(oJson);
    Query.DataSet.Next;
  end;
  Res.Send<TJSONArray>(aJson);
end;

class procedure TProdutosController.GetProdutoPorCodigo(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Query    : iQuery;
  Codigo: integer;
  oJson    : TJSONObject;
  CodPro: Integer;
  Produto: TProdutos;
begin
  Query := TDatabase.Query;
  Query.Clear;
  Codigo := Req.Params.Items['codigo'].ToInteger;
  Query.Add('SELECT P.PRO_CODIGO, P.PRO_VALORV, P.PRO_VALORC, P.PRO_VALORV_PRAZO, P.PRO_VALOR_DINHEIRO, P.PRO_GRU, P.PRO_FOR, ');
  Query.Add('P.PRO_GRUPO1, P.PRO_MODELO, P.PRO_MARCA, P.PRO_COLECAO, P.PRO_REFERENCIA, P.PRO_EMBALAGEM, P.PRO_QUANTIDADE, ');
  Query.Add('G.GRU_G1, G1.G1_NOME, ');
  Query.Add('(SELECT FIRST 1 GRA_CODIGO FROM GRADES WHERE GRA_PRO = P.PRO_CODIGO) GRA_CODIGO ');
  Query.Add('FROM PRODUTOS P ');
  Query.Add('LEFT JOIN GRUPOS G ON P.PRO_GRU = G.GRU_CODIGO ');
  Query.Add('LEFT JOIN GRUPO_1 G1 ON G1.G1_CODIGO = COALESCE(P.PRO_GRUPO1, G.GRU_G1) ');
  Query.Add('WHERE P.PRO_CODIGO = :CODIGO');
  Query.AddParam('CODIGO', Codigo);
  Query.Open;
  if not Query.DataSet.IsEmpty then
  begin
    CodPro := Query.DataSet.FieldByName('PRO_CODIGO').AsInteger;
    Produto := TProdutos.Create(TDatabase.Connection);
    try
      Produto.BuscaDadosTabela(CodPro);
      oJson := Produto.ToJsonObject;
      oJson.AddPair('valor', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_VALORV').AsCurrency));
      oJson.AddPair('valorv', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_VALORV').AsCurrency));
      oJson.AddPair('valorc', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_VALORC').AsCurrency));
      oJson.AddPair('valorv_prazo', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_VALORV_PRAZO').AsCurrency));
      oJson.AddPair('valor_dinheiro', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_VALOR_DINHEIRO').AsCurrency));
      oJson.AddPair('categoria', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_GRU').AsInteger));
      oJson.AddPair('pro_for', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_FOR').AsInteger));
      oJson.AddPair('codfor', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_FOR').AsInteger));
      oJson.AddPair('grade', TJSONNumber.Create(Query.DataSet.FieldByName('GRA_CODIGO').AsInteger));
      oJson.AddPair('grupo', TJSONNumber.Create(Query.DataSet.FieldByName('GRU_G1').AsInteger));
      oJson.AddPair('g1_nome', Query.DataSet.FieldByName('G1_NOME').AsString);
      oJson.AddPair('pro_grupo1', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_GRUPO1').AsInteger));
      oJson.AddPair('pro_modelo', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_MODELO').AsInteger));
      oJson.AddPair('modelo', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_MODELO').AsInteger));
      oJson.AddPair('subgrupo', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_GRU').AsInteger));
      oJson.AddPair('pro_cor', '');
      oJson.AddPair('cor', '');
      oJson.AddPair('pro_marca', Query.DataSet.FieldByName('PRO_MARCA').AsString);
      oJson.AddPair('marca', Query.DataSet.FieldByName('PRO_MARCA').AsString);
      oJson.AddPair('pro_colecao', Query.DataSet.FieldByName('PRO_COLECAO').AsString);
      oJson.AddPair('colecao', Query.DataSet.FieldByName('PRO_COLECAO').AsString);
      oJson.AddPair('pro_referencia', Query.DataSet.FieldByName('PRO_REFERENCIA').AsString);
      oJson.AddPair('referencia', Query.DataSet.FieldByName('PRO_REFERENCIA').AsString);
      oJson.AddPair('embalagem', Query.DataSet.FieldByName('PRO_EMBALAGEM').AsString);
      oJson.AddPair('pro_embalagem', Query.DataSet.FieldByName('PRO_EMBALAGEM').AsString);
      oJson.AddPair('quantidade', TJSONNumber.Create(Query.DataSet.FieldByName('PRO_QUANTIDADE').AsFloat));
      if oJson.GetValue('pro_cfop') = nil then oJson.AddPair('pro_cfop', Produto.Cfop);
      if oJson.GetValue('PRO_COD_FISCAL') = nil then oJson.AddPair('PRO_COD_FISCAL', TJSONNumber.Create(Produto.Pro_cod_fiscal));
      if oJson.GetValue('PRO_FISCAL_GERAR') = nil then oJson.AddPair('PRO_FISCAL_GERAR', Produto.Pro_fiscal_gerar);
      if oJson.GetValue('PRO_EMITIR_NEGATIVO') = nil then oJson.AddPair('PRO_EMITIR_NEGATIVO', Produto.Pro_emitir_negativo);
      if oJson.GetValue('PRO_CFOP') = nil then oJson.AddPair('PRO_CFOP', Produto.Cfop);
      Res.Send<TJSONObject>(oJson);
    finally
      Produto.DisposeOf;
    end;
  end else
    Res.Send<TJSONObject>(TJSONObject.Create.AddPair('message', 'Produto not found')).Status(THTTPStatus.BadRequest);
end;

class procedure TProdutosController.GetNiveisProduto(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  Codigo: integer;
  aJson: TJSONArray;
begin  
  Codigo := Req.Params.Items['codigo'].ToInteger;
  aJson := BuscaNiveisProduto(Codigo);
  if aJson.Count > 0 then
    Res.Send<TJSONArray>(aJson)
  else
    Res.Send<TJSONObject>(TJSONObject.Create.AddPair('message', 'Niveis not found')).Status(THTTPStatus.BadRequest);
end;

class function TProdutosController.BuscaNiveisProduto(CodPro: integer): TJsonArray;
var
  Niveis: TNivel;
  ListaNiveis: TList<TNivel>;
  i: Integer;
begin
  Niveis := TNivel.Create(TDatabase.Connection);
  Niveis.CriaTabela;
  Result := TJSONArray.Create;
  ListaNiveis := Niveis.PreencheListaWhere<TNivel>('NI_PRO='+CodPro.ToString, 'NI_CODIGO');
  for i := 0 to Pred(ListaNiveis.Count) do
    Result.AddElement(ListaNiveis[i].ToJsonObject); 
end;

class procedure TProdutosController.Post(Req: THorseRequest; Res: THorseResponse);
var
  Produtos: TProdutos;
  lJsonObj: TJSONObject;
  Query: iQuery;
begin
  try
    Produtos := TProdutos.Create(TDatabase.Connection).fromJson<TProdutos>(Req.Body);
    Produtos.CriaTabela;

    if Req.Body <> '' then
    begin
      lJsonObj := TJSONObject.ParseJSONValue(Req.Body) as TJSONObject;
      if Assigned(lJsonObj) then
      begin
        try
          if lJsonObj.GetValue('pro_cod_fiscal') <> nil then
            Produtos.Pro_cod_fiscal := StrToIntDef(lJsonObj.GetValue('pro_cod_fiscal').Value, 0)
          else if lJsonObj.GetValue('Pro_cod_fiscal') <> nil then
            Produtos.Pro_cod_fiscal := StrToIntDef(lJsonObj.GetValue('Pro_cod_fiscal').Value, 0)
          else if lJsonObj.GetValue('proCodFiscal') <> nil then
            Produtos.Pro_cod_fiscal := StrToIntDef(lJsonObj.GetValue('proCodFiscal').Value, 0);

          if lJsonObj.GetValue('pro_fiscal_gerar') <> nil then
            Produtos.Pro_fiscal_gerar := lJsonObj.GetValue('pro_fiscal_gerar').Value
          else if lJsonObj.GetValue('Pro_fiscal_gerar') <> nil then
            Produtos.Pro_fiscal_gerar := lJsonObj.GetValue('Pro_fiscal_gerar').Value
          else if lJsonObj.GetValue('proFiscalGerar') <> nil then
            Produtos.Pro_fiscal_gerar := lJsonObj.GetValue('proFiscalGerar').Value;

          if lJsonObj.GetValue('pro_emitir_negativo') <> nil then
            Produtos.Pro_emitir_negativo := lJsonObj.GetValue('pro_emitir_negativo').Value
          else if lJsonObj.GetValue('Pro_emitir_negativo') <> nil then
            Produtos.Pro_emitir_negativo := lJsonObj.GetValue('Pro_emitir_negativo').Value
          else if lJsonObj.GetValue('proEmitirNegativo') <> nil then
            Produtos.Pro_emitir_negativo := lJsonObj.GetValue('proEmitirNegativo').Value;
        finally
          lJsonObj.Free;
        end;
      end;
    end;

    if Produtos.Codigo = 0 then
      Produtos.Codigo := GeraCodigo('PRODUTOS', 'PRO_CODIGO');

    if Produtos.Grupo1 <= 0 then
    begin
      try
        Query := TDatabase.Query;
        Query.Clear;
        Query.Add('SELECT FIRST 1 G1_CODIGO FROM GRUPO_1 ORDER BY G1_CODIGO');
        Query.Open;
        if not Query.Dataset.Eof then
          Produtos.Grupo1 := Query.Dataset.FieldByName('G1_CODIGO').AsInteger;
      except
      end;
    end;

    if Produtos.Gru <= 0 then
    begin
      try
        Query := TDatabase.Query;
        Query.Clear;
        Query.Add('SELECT FIRST 1 GRU_CODIGO FROM GRUPOS ORDER BY GRU_CODIGO');
        Query.Open;
        if not Query.Dataset.Eof then
          Produtos.Gru := Query.Dataset.FieldByName('GRU_CODIGO').AsInteger;
      except
      end;
    end;

    if Produtos.CodFor <= 0 then
      Produtos.CodFor := 1;
    if Produtos.Embalagem = '' then
      Produtos.Embalagem := 'UN';
    if Produtos.Estado = '' then
      Produtos.Estado := 'ATIVO';

    Produtos.SalvaNoBanco(1);

    try
      Query := TDatabase.Query;
      Query.Clear;
      Query.Add('UPDATE PRODUTOS SET ');
      Query.Add('PRO_COD_FISCAL = :PRO_COD_FISCAL, ');
      Query.Add('PRO_FISCAL_GERAR = :PRO_FISCAL_GERAR, ');
      Query.Add('PRO_EMITIR_NEGATIVO = :PRO_EMITIR_NEGATIVO ');
      Query.Add('WHERE PRO_CODIGO = :PRO_CODIGO');
      Query.AddParam('PRO_COD_FISCAL', Produtos.Pro_cod_fiscal);
      if Produtos.Pro_fiscal_gerar <> '' then
        Query.AddParam('PRO_FISCAL_GERAR', Produtos.Pro_fiscal_gerar)
      else
        Query.AddParam('PRO_FISCAL_GERAR', 'S');
      if Produtos.Pro_emitir_negativo <> '' then
        Query.AddParam('PRO_EMITIR_NEGATIVO', Produtos.Pro_emitir_negativo)
      else
        Query.AddParam('PRO_EMITIR_NEGATIVO', 'N');
      Query.AddParam('PRO_CODIGO', Produtos.Codigo);
      Query.ExecSQL;
    except
    end;

    Res.Send<TJSONObject>(Produtos.ToJsonObject).Status(THTTPStatus.Created);
  finally
    Produtos.DisposeOf;
  end;
end;

class procedure TProdutosController.Put(Req: THorseRequest; Res: THorseResponse);
var
  Produtos: TProdutos;
  lJsonObj: TJSONObject;
  Query: iQuery;
begin
  try
    Produtos := TProdutos.Create(TDatabase.Connection).fromJson<TProdutos>(Req.Body);
    Produtos.CriaTabela;

    if Req.Body <> '' then
    begin
      lJsonObj := TJSONObject.ParseJSONValue(Req.Body) as TJSONObject;
      if Assigned(lJsonObj) then
      begin
        try
          if lJsonObj.GetValue('pro_cod_fiscal') <> nil then
            Produtos.Pro_cod_fiscal := StrToIntDef(lJsonObj.GetValue('pro_cod_fiscal').Value, 0)
          else if lJsonObj.GetValue('Pro_cod_fiscal') <> nil then
            Produtos.Pro_cod_fiscal := StrToIntDef(lJsonObj.GetValue('Pro_cod_fiscal').Value, 0)
          else if lJsonObj.GetValue('proCodFiscal') <> nil then
            Produtos.Pro_cod_fiscal := StrToIntDef(lJsonObj.GetValue('proCodFiscal').Value, 0);

          if lJsonObj.GetValue('pro_fiscal_gerar') <> nil then
            Produtos.Pro_fiscal_gerar := lJsonObj.GetValue('pro_fiscal_gerar').Value
          else if lJsonObj.GetValue('Pro_fiscal_gerar') <> nil then
            Produtos.Pro_fiscal_gerar := lJsonObj.GetValue('Pro_fiscal_gerar').Value
          else if lJsonObj.GetValue('proFiscalGerar') <> nil then
            Produtos.Pro_fiscal_gerar := lJsonObj.GetValue('proFiscalGerar').Value;

          if lJsonObj.GetValue('pro_emitir_negativo') <> nil then
            Produtos.Pro_emitir_negativo := lJsonObj.GetValue('pro_emitir_negativo').Value
          else if lJsonObj.GetValue('Pro_emitir_negativo') <> nil then
            Produtos.Pro_emitir_negativo := lJsonObj.GetValue('Pro_emitir_negativo').Value
          else if lJsonObj.GetValue('proEmitirNegativo') <> nil then
            Produtos.Pro_emitir_negativo := lJsonObj.GetValue('proEmitirNegativo').Value;
        finally
          lJsonObj.Free;
        end;
      end;
    end;

    if Produtos.Grupo1 <= 0 then
    begin
      try
        Query := TDatabase.Query;
        Query.Clear;
        Query.Add('SELECT FIRST 1 G1_CODIGO FROM GRUPO_1 ORDER BY G1_CODIGO');
        Query.Open;
        if not Query.Dataset.Eof then
          Produtos.Grupo1 := Query.Dataset.FieldByName('G1_CODIGO').AsInteger;
      except
      end;
    end;

    if Produtos.Gru <= 0 then
    begin
      try
        Query := TDatabase.Query;
        Query.Clear;
        Query.Add('SELECT FIRST 1 GRU_CODIGO FROM GRUPOS ORDER BY GRU_CODIGO');
        Query.Open;
        if not Query.Dataset.Eof then
          Produtos.Gru := Query.Dataset.FieldByName('GRU_CODIGO').AsInteger;
      except
      end;
    end;

    Produtos.SalvaNoBanco(1);

    try
      Query := TDatabase.Query;
      Query.Clear;
      Query.Add('UPDATE PRODUTOS SET ');
      Query.Add('PRO_COD_FISCAL = :PRO_COD_FISCAL, ');
      Query.Add('PRO_FISCAL_GERAR = :PRO_FISCAL_GERAR, ');
      Query.Add('PRO_EMITIR_NEGATIVO = :PRO_EMITIR_NEGATIVO ');
      Query.Add('WHERE PRO_CODIGO = :PRO_CODIGO');
      Query.AddParam('PRO_COD_FISCAL', Produtos.Pro_cod_fiscal);
      if Produtos.Pro_fiscal_gerar <> '' then
        Query.AddParam('PRO_FISCAL_GERAR', Produtos.Pro_fiscal_gerar)
      else
        Query.AddParam('PRO_FISCAL_GERAR', 'S');
      if Produtos.Pro_emitir_negativo <> '' then
        Query.AddParam('PRO_EMITIR_NEGATIVO', Produtos.Pro_emitir_negativo)
      else
        Query.AddParam('PRO_EMITIR_NEGATIVO', 'N');
      Query.AddParam('PRO_CODIGO', Produtos.Codigo);
      Query.ExecSQL;
    except
    end;

    Res.Send<TJSONObject>(Produtos.ToJsonObject).Status(THTTPStatus.OK);
  finally
    Produtos.DisposeOf;
  end;
end;

class procedure TProdutosController.SalvarCadastroRapido(Req: THorseRequest; Res: THorseResponse);
var
  LBodyObj: TJSONObject;
  Query: iQuery;
  Cod, Gru, Gru1, ModCod, Forn: Integer;
  ValVista, ValCusto, ValPrazo, ValDinheiro: Double;
  Qtd, QtdMin: Double;
  Nome, Desc, CodBarra, Estado, ValStr, Embalagem: string;
  MarcaStr, ColecaoStr, RefStr: string;
  Exists: Boolean;

  function ParseDoubleField(const FieldNames: array of string): Double;
  var
    fname: string;
    jsVal: TJSONValue;
  begin
    Result := 0.0;
    for fname in FieldNames do
    begin
      jsVal := LBodyObj.GetValue(fname);
      if Assigned(jsVal) and not jsVal.Null then
      begin
        ValStr := jsVal.Value;
        Result := StrToFloatDef(StringReplace(ValStr, ',', '.', [rfReplaceAll]), 0.0);
        if Result > 0 then Exit;
      end;
    end;
  end;

  function ParseIntField(const FieldNames: array of string; DefaultVal: Integer): Integer;
  var
    fname: string;
    jsVal: TJSONValue;
  begin
    Result := DefaultVal;
    for fname in FieldNames do
    begin
      jsVal := LBodyObj.GetValue(fname);
      if Assigned(jsVal) and not jsVal.Null then
      begin
        Result := StrToIntDef(jsVal.Value, DefaultVal);
        if Result > 0 then Exit;
      end;
    end;
  end;

begin
  try
    LBodyObj := Req.Body<TJSONObject>;
    if not Assigned(LBodyObj) then
    begin
      Res.Send<TJSONObject>(TJSONObject.Create.AddPair('erro', 'Payload JSON invalido')).Status(THTTPStatus.BadRequest);
      Exit;
    end;

    Cod := ParseIntField(['codigo', 'Pro_codigo', 'pro_codigo', 'PRO_CODIGO'], 0);
    if Cod <= 0 then
      Cod := GeraCodigo('PRODUTOS', 'PRO_CODIGO');

    Nome := '';
    if LBodyObj.GetValue('nome') <> nil then Nome := LBodyObj.GetValue('nome').Value
    else if LBodyObj.GetValue('Nome') <> nil then Nome := LBodyObj.GetValue('Nome').Value
    else if LBodyObj.GetValue('Pro_nome') <> nil then Nome := LBodyObj.GetValue('Pro_nome').Value;
    Nome := UpperCase(Trim(Nome));
    Desc := Copy(Nome, 1, 30);

    CodBarra := '';
    if LBodyObj.GetValue('codbarra') <> nil then CodBarra := LBodyObj.GetValue('codbarra').Value
    else if LBodyObj.GetValue('Codbarra') <> nil then CodBarra := LBodyObj.GetValue('Codbarra').Value
    else if LBodyObj.GetValue('pro_codbarra') <> nil then CodBarra := LBodyObj.GetValue('pro_codbarra').Value;

    ValCusto := ParseDoubleField(['valorc', 'Valorc', 'pro_valorc', 'PRO_VALORC']);
    ValVista := ParseDoubleField(['valor', 'Valor', 'valorv', 'Valorv', 'pro_valor', 'PRO_VALORV']);
    ValDinheiro := ParseDoubleField(['valor_dinheiro', 'Valor_dinheiro', 'valordinheiro', 'pro_valor_dinheiro', 'PRO_VALOR_DINHEIRO']);
    ValPrazo := ParseDoubleField(['valorv_prazo', 'Valorv_prazo', 'pro_valorv_prazo', 'PRO_VALORV_PRAZO', 'valorprazo', 'valorp', 'pro_valorp']);

    if ValDinheiro <= 0 then ValDinheiro := ValVista;
    if ValPrazo <= 0 then ValPrazo := ValVista;

    Gru := ParseIntField(['subgrupo', 'Subgrupo', 'categoria', 'Categoria', 'pro_gru', 'PRO_GRU'], 1);
    Gru1 := ParseIntField(['grupo', 'Grupo', 'pro_grupo1', 'PRO_GRUPO1', 'g1', 'G1'], 0);
    ModCod := ParseIntField(['modelo', 'Modelo', 'pro_modelo', 'PRO_MODELO'], 0);
    Forn := ParseIntField(['pro_for', 'Pro_for', 'PRO_FOR', 'fornecedor', 'Fornecedor', 'codfor', 'CodFor'], 1);

    // Se Gru1 <= 0, busca o vinculo GRU_G1 de GRUPOS
    if (Gru1 <= 0) and (Gru > 0) then
    begin
      try
        Query := TDatabase.Query;
        Query.Clear;
        Query.Add('SELECT FIRST 1 GRU_G1 FROM GRUPOS WHERE GRU_CODIGO = :GRU');
        Query.AddParam('GRU', Gru);
        Query.Open;
        if not Query.Dataset.Eof then
          Gru1 := Query.Dataset.FieldByName('GRU_G1').AsInteger;
      except
      end;
    end;

    // Se ainda <= 0, busca o primeiro G1_CODIGO existente em GRUPO_1
    if Gru1 <= 0 then
    begin
      try
        Query := TDatabase.Query;
        Query.Clear;
        Query.Add('SELECT FIRST 1 G1_CODIGO FROM GRUPO_1 ORDER BY G1_CODIGO');
        Query.Open;
        if not Query.Dataset.Eof then
          Gru1 := Query.Dataset.FieldByName('G1_CODIGO').AsInteger;
      except
      end;
    end;

    // Se Gru <= 0, busca o primeiro GRU_CODIGO em GRUPOS
    if Gru <= 0 then
    begin
      try
        Query := TDatabase.Query;
        Query.Clear;
        Query.Add('SELECT FIRST 1 GRU_CODIGO FROM GRUPOS ORDER BY GRU_CODIGO');
        Query.Open;
        if not Query.Dataset.Eof then
          Gru := Query.Dataset.FieldByName('GRU_CODIGO').AsInteger;
      except
      end;
    end;

    // Se ModCod <= 0, busca o primeiro MOD_CODIGO em MODELOS se houver
    if ModCod <= 0 then
    begin
      try
        Query := TDatabase.Query;
        Query.Clear;
        Query.Add('SELECT FIRST 1 MOD_CODIGO FROM MODELOS ORDER BY MOD_CODIGO');
        Query.Open;
        if not Query.Dataset.Eof then
          ModCod := Query.Dataset.FieldByName('MOD_CODIGO').AsInteger;
      except
      end;
    end;

    // Se Forn <= 0, busca o primeiro FOR_CODIGO em FORNECEDORES
    if Forn <= 0 then
    begin
      try
        Query := TDatabase.Query;
        Query.Clear;
        Query.Add('SELECT FIRST 1 FOR_CODIGO FROM FORNECEDORES ORDER BY FOR_CODIGO');
        Query.Open;
        if not Query.Dataset.Eof then
          Forn := Query.Dataset.FieldByName('FOR_CODIGO').AsInteger
        else
          Forn := 1;
      except
        Forn := 1;
      end;
    end;



    MarcaStr := '';
    if LBodyObj.GetValue('marca') <> nil then MarcaStr := LBodyObj.GetValue('marca').Value
    else if LBodyObj.GetValue('pro_marca') <> nil then MarcaStr := LBodyObj.GetValue('pro_marca').Value;

    ColecaoStr := '';
    if LBodyObj.GetValue('colecao') <> nil then ColecaoStr := LBodyObj.GetValue('colecao').Value
    else if LBodyObj.GetValue('pro_colecao') <> nil then ColecaoStr := LBodyObj.GetValue('pro_colecao').Value;

    RefStr := '';
    if LBodyObj.GetValue('referencia') <> nil then RefStr := LBodyObj.GetValue('referencia').Value
    else if LBodyObj.GetValue('pro_referencia') <> nil then RefStr := LBodyObj.GetValue('pro_referencia').Value;

    Estado := 'ATIVO';
    if LBodyObj.GetValue('estado') <> nil then Estado := LBodyObj.GetValue('estado').Value
    else if LBodyObj.GetValue('Estado') <> nil then Estado := LBodyObj.GetValue('Estado').Value;

    Embalagem := 'UN';
    if LBodyObj.GetValue('embalagem') <> nil then Embalagem := LBodyObj.GetValue('embalagem').Value
    else if LBodyObj.GetValue('Embalagem') <> nil then Embalagem := LBodyObj.GetValue('Embalagem').Value
    else if LBodyObj.GetValue('pro_embalagem') <> nil then Embalagem := LBodyObj.GetValue('pro_embalagem').Value
    else if LBodyObj.GetValue('PRO_EMBALAGEM') <> nil then Embalagem := LBodyObj.GetValue('PRO_EMBALAGEM').Value;
    Embalagem := UpperCase(Trim(Embalagem));
    if Embalagem = '' then Embalagem := 'UN';

    Qtd := ParseDoubleField(['quantidade', 'Quantidade', 'pro_quantidade', 'PRO_QUANTIDADE']);
    QtdMin := ParseDoubleField(['quantidadem', 'Quantidadem', 'pro_quantidadem', 'PRO_QUANTIDADEM']);

    Query := TDatabase.Query;
    Query.Clear;
    Query.Add('SELECT FIRST 1 PRO_CODIGO FROM PRODUTOS WHERE PRO_CODIGO = :CODIGO');
    Query.AddParam('CODIGO', Cod);
    Query.Open;
    Exists := not Query.Dataset.Eof;

    Query.Clear;
    if Exists then
    begin
      Query.Add('UPDATE PRODUTOS SET ');
      Query.Add('PRO_NOME = :NOME, ');
      Query.Add('PRO_DESCRICAO = :DESCRICAO, ');
      Query.Add('PRO_VALORV = :VALORV, ');
      Query.Add('PRO_VALORC = :VALORC, ');
      Query.Add('PRO_VALORV_PRAZO = :VALORPRAZO, ');
      Query.Add('PRO_VALOR_DINHEIRO = :VALORDINHEIRO, ');
      Query.Add('PRO_GRU = :GRU, ');
      Query.Add('PRO_GRUPO1 = :GRU1, ');
      Query.Add('PRO_MODELO = :MODELO, ');
      Query.Add('PRO_MARCA = :MARCA, ');
      Query.Add('PRO_COLECAO = :COLECAO, ');
      Query.Add('PRO_REFERENCIA = :REFERENCIA, ');
      Query.Add('PRO_FOR = :FORN, ');
      Query.Add('PRO_CODBARRA = :CODBARRA, ');
      Query.Add('PRO_EMBALAGEM = :EMBALAGEM, ');
      Query.Add('PRO_QUANTIDADE = :QUANTIDADE, ');
      Query.Add('PRO_QUANTIDADEM = :QUANTIDADEM, ');
      Query.Add('PRO_ESTADO = :ESTADO ');
      Query.Add('WHERE PRO_CODIGO = :CODIGO');
    end
    else
    begin
      Query.Add('INSERT INTO PRODUTOS (');
      Query.Add('PRO_CODIGO, PRO_NOME, PRO_DESCRICAO, PRO_VALORV, PRO_VALORC, ');
      Query.Add('PRO_VALORV_PRAZO, PRO_VALOR_DINHEIRO, PRO_GRU, PRO_GRUPO1, PRO_MODELO, ');
      Query.Add('PRO_MARCA, PRO_COLECAO, PRO_REFERENCIA, PRO_FOR, ');
      Query.Add('PRO_CODBARRA, PRO_EMBALAGEM, PRO_ESTADO, PRO_QUANTIDADE, PRO_QUANTIDADEM');
      Query.Add(') VALUES (');
      Query.Add(':CODIGO, :NOME, :DESCRICAO, :VALORV, :VALORC, ');
      Query.Add(':VALORPRAZO, :VALORDINHEIRO, :GRU, :GRU1, :MODELO, ');
      Query.Add(':MARCA, :COLECAO, :REFERENCIA, :FORN, ');
      Query.Add(':CODBARRA, :EMBALAGEM, :ESTADO, :QUANTIDADE, :QUANTIDADEM');
      Query.Add(')');
    end;

    Query.AddParam('CODIGO', Cod);
    Query.AddParam('NOME', Nome);
    Query.AddParam('DESCRICAO', Desc);
    Query.AddParam('VALORV', ValVista);
    Query.AddParam('VALORC', ValCusto);
    Query.AddParam('VALORPRAZO', ValPrazo);
    Query.AddParam('VALORDINHEIRO', ValDinheiro);
    Query.AddParam('GRU', Gru);
    Query.AddParam('GRU1', Gru1);
    Query.AddParam('MODELO', ModCod);
    Query.AddParam('MARCA', MarcaStr);
    Query.AddParam('COLECAO', ColecaoStr);
    Query.AddParam('REFERENCIA', RefStr);
    Query.AddParam('FORN', Forn);
    Query.AddParam('CODBARRA', CodBarra);
    Query.AddParam('EMBALAGEM', Embalagem);
    Query.AddParam('QUANTIDADE', Qtd);
    Query.AddParam('QUANTIDADEM', QtdMin);
    Query.AddParam('ESTADO', Estado);
    Query.ExecSQL;

    // Atualizacao de campos opcionais protegida contra erro de coluna inexistente
    try
      Query.Clear;
      Query.Add('UPDATE PRODUTOS SET PRO_CADASTRAR = ''N'' WHERE PRO_CODIGO = :COD');
      Query.AddParam('COD', Cod);
      Query.ExecSQL;
    except
    end;

    try
      Query.Clear;
      Query.Add('UPDATE PRODUTOS SET PRO_FISCAL_GERAR = ''S'', PRO_EMITIR_NEGATIVO = ''N'' WHERE PRO_CODIGO = :COD');
      Query.AddParam('COD', Cod);
      Query.ExecSQL;
    except
    end;

    Res.Send<TJSONObject>(TJSONObject.Create
      .AddPair('sucesso', TJSONBool.Create(True))
      .AddPair('codigo', TJSONNumber.Create(Cod))
      .AddPair('nome', Nome)
    ).Status(THTTPStatus.OK);
  except
    on E: Exception do
      Res.Send<TJSONObject>(TJSONObject.Create.AddPair('erro', E.Message)).Status(THTTPStatus.InternalServerError);
  end;
end;

class procedure TProdutosController.Registrar;
begin
  THorse.Get('/v1/produtos', Get);
  THorse.Post('/v1/produtos', Post);
  THorse.Put('/v1/produtos', Put);
  THorse.Post('/v1/produtos/cadastro-rapido', SalvarCadastroRapido);
  THorse.Put('/v1/produtos/cadastro-rapido', SalvarCadastroRapido);
  THorse.Get('/v1/produtos/:codigo', GetProdutoPorCodigo);
  THorse.Get('/v1/produtos/:codigo/niveis', GetNiveisProduto);
  THorse.Get('/v1/categorias', GetCategorias);
  THorse.Get('/v1/categorias/:codigo/foto', GetFotoCategoria);
  THorse.Get('/v1/produtos/:codigo/foto', GetFotoProduto);
  THorse.Post('/v1/produtos/:codigo/foto', PostFotoProduto);
  THorse.Get('/v1/produtos/grades/:codigo', GetGradesProduto);
  THorse.Get('/v1/produtos/grades/:codigo/:tamanho', GetGradeProduto);
end;

initialization
  Swagger
    .Path('produtos')
      .Tag('produtos')
      .GET('Lista Produtos', 'Lista produtos por filtros')
        .AddResponse(200, 'Operacao bem sucedida')
          .Schema(TProdutos)
          .IsArray(True)
        .&End
        .AddResponse(400).&End
        .AddResponse(500).&End
      .&End
      .POST('Criar Produtos', 'Cria um(a) novo(a) Produtos')
        .AddParamBody('Dados do(a) Produtos', 'Produtos')
          .Required(True)
          .Schema(TProdutos)
        .&End
        .AddResponse(201, 'Created')
          .Schema(TProdutos)
        .&End
        .AddResponse(400, 'BadRequest')
          .Schema(TAPIError)
        .&End
        .AddResponse(500).&End
      .&End
      .PUT('Atualiza Produtos', 'Atualiza os dados de um(a) Produtos')
        .AddParamBody('Dados do(a) Produtos', 'Produtos')
          .Required(True)
          .Schema(TProdutos)
        .&End
        .AddResponse(200, 'Ok')
          .Schema(TProdutos)
        .&End
        .AddResponse(400, 'BadRequest')
          .Schema(TAPIError)
        .&End
        .AddResponse(500).&End
      .&End
    .&End

    .Path('produtos/{codigo}')
      .Tag('produtos')
      .GET('Obtem Produto por codigo', 'Retorna produto por codigo')
        .AddParamPath('codigo', 'Codigo do produto').Required(True).Schema(SWAG_INTEGER).&End
        .AddResponse(200).&End
        .AddResponse(400).&End
        .AddResponse(500).&End
      .&End
    .&End

    .Path('produtos/{codigo}/niveis')
      .Tag('produtos')
      .GET('Obtem niveis do produto', 'Retorna grades/niveis do produto')
        .AddParamPath('codigo', 'Codigo do produto').Required(True).Schema(SWAG_INTEGER).&End
        .AddResponse(200).&End
      .&End
    .&End

    .Path('categorias')
      .Tag('produtos')
      .GET('Categorias', 'Lista categorias')
        .AddResponse(200).&End
      .&End
    .&End

    .Path('categorias/{codigo}/foto')
      .Tag('produtos')
      .GET('Foto da categoria', 'Retorna foto da categoria')
        .AddParamPath('codigo', 'Codigo da categoria').Required(True).Schema(SWAG_INTEGER).&End
        .AddResponse(200).&End
      .&End
    .&End

    .Path('produtos/{codigo}/foto')
      .Tag('produtos')
      .GET('Foto do produto', 'Retorna foto do produto')
        .AddParamPath('codigo', 'Codigo do produto').Required(True).Schema(SWAG_INTEGER).&End
        .AddResponse(200).&End
      .&End
    .&End

    .Path('produtos/grades/{codigo}')
      .Tag('produtos')
      .GET('Grades do produto', 'Retorna grades do produto')
        .AddParamPath('codigo', 'Codigo do produto').Required(True).Schema(SWAG_INTEGER).&End
        .AddResponse(200).&End
      .&End
    .&End

    .Path('produtos/grades/{codigo}/{tamanho}')
      .Tag('produtos')
      .GET('Grade por tamanho', 'Retorna grade do produto por tamanho')
        .AddParamPath('codigo', 'Codigo do produto').Required(True).Schema(SWAG_INTEGER).&End
        .AddParamPath('tamanho', 'Sigla do tamanho').Required(True).Schema(SWAG_STRING).&End
        .AddResponse(200).&End
      .&End
    .&End

  .&End

end.
