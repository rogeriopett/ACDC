//Atualizacoes:
//2026.11.30 - Libera o objeto do GetUserFromToken depois do uso (vazava memoria a cada chamada).
//2026.12.10 - Modulos: o menu normal (tipo 1) recebe a empresa e deixa de fora os itens (e os filhos deles) de modulos que a empresa
//             nao tem habilitados (MEN_MODULO x EMPRESASMODULOS/MODULOS). Sem empresa, saem so os itens sem modulo.
//2026.12.10 - MenuFilhos: o erro da consulta vai para o log e a funcao devolve a lista (vazia) em vez de um Result sem valor;
//             a query e liberada no finally.
//2026.12.10 - Pagina inicial do Angus: o menu devolve tambem MEN_TIPO e o icone (MEN_ICONE como ICONE, porque o PettMenuSlider
//             desenharia o MEN_ICONE como texto). Ops favoritos e favoritar (tabela USUARIOSFAVORITOS, TBUsuariosFavoritos).
unit Root.Menu;

interface

uses Horse, System.JSON, System.SysUtils, DataSet.Serialize, Main, DataModAngus, FireDAC.Comp.Client;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Listar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function MenuFilhos(DM: TDMAngus; MenuPai: Integer; Tipo: String='1'; Empresa: String=''; Usuario: Integer=0): TJSONArray;
function Favoritos(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Favoritar(DM: TDMAngus; Req: THorseRequest): TJSONObject;

const
  PrefixLog='ROOT.MENU: ';
  Campos='MEN_CODIGO, MEN_LINK, MEN_DROP, MEN_MENUTITLE, MEN_PAI, MEN_TARGET, MEN_DESCRICAO, MEN_TIPO, MEN_ICONE as ICONE';
  //item sem modulo ou de modulo ativo e habilitado na empresa (:empresa = EMP_HASH) a que o usuario tem acesso.
  FiltroModulo=
    ' and (coalesce(MEN_MODULO,0)=0 or MEN_MODULO in ('+
    'select EMM_MODULO from EMPRESASMODULOS '+
    'inner join EMPRESAS on EMM_EMPRESA=EMP_CODIGO '+
    'inner join MODULOS on EMM_MODULO=MOD_CODIGO '+
    'inner join USUEMP on USE_EMPRESA=EMP_CODIGO and USE_USUARIO=:usuario and USE_ACESSO=''S'' '+
    'where EMP_HASH=:empresa and EMM_ACESSO=''S'' and MOD_STATUS=''A''))';
  MaxFavoritos=24;

implementation
uses Funcoes;

procedure RegistrarRotas;
begin
//  THorse.Post('/menu', VerificarOperacao);
  THorse.AddCallback(FormMain.Privado()).Post('/menu', VerificarOperacao);
  FormMain.Logar(PrefixLog+'Registrou rotas.');
end;

procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  DM: TDMAngus;
  Retorno: TJSONObject;
  Operacao: String;
begin
  DM:=nil;
  try
    try
      DM:=TDMAngus.Create(nil);

      Operacao:=Req.ContentFields.Field('op').AsString;

      if Operacao='menu'      then Res.Send( Listar(DM,Req)    ).Status(200) else
      if Operacao='favoritos' then Res.Send( Favoritos(DM,Req) ).Status(200) else
      if Operacao='favoritar' then Res.Send( Favoritar(DM,Req) ).Status(200) else
      begin
        FormMain.Logar(PrefixLog+'sem op.');
        raise Exception.Create('Recurso não encontrado.');
      end;

    except on ex:Exception do
      begin
        Retorno:=TJSONObject.Create;
        Retorno.AddPair('erro','S');
        Retorno.AddPair('token','valido');
        Retorno.AddPair('msg',ex.Message);
        Res.Send<TJSONObject>(Retorno).Status(404);
      end;
    end;

  finally
     FreeAndNil(DM);
  end;
end;

function Listar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
var Body: TJSONObject;
  MenuItem, Retorno, Usuario: TJSONObject;
  Listagem: TJSONArray;
  Empresa: String;
  CodigoUsuario: Integer;
begin
  Usuario:=GetUserFromToken(Req);
  try
    CodigoUsuario:=Usuario.GetValue<Integer>('USU_CODIGO');
    DM.TBUsuarios.Close;
    DM.TBUsuarios.ParamByName('codigo').AsString:=CodigoUsuario.ToString;
    DM.TBUsuarios.Open;

    FormMain.Logar(PrefixLog+'(menu) Usuario: '+CodigoUsuario.ToString);
  finally
    FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
  end;
  Empresa:=San(Req.ContentFields.Field('empresa').AsString); //EMP_HASH da empresa escolhida (vazio = nenhuma).

  //menu normal (o unico filtrado pelos modulos da empresa).
  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select '+Campos+' from MENU where MEN_PAI=0 and MEN_TIPO=''1'''+FiltroModulo+' order by MEN_ORDEM');
  DM.Query1.ParamByName('empresa').AsString:=Empresa;
  DM.Query1.ParamByName('usuario').AsInteger:=CodigoUsuario;
  DM.Query1.Open;
  DM.Query1.First;

  Listagem:=TJSONArray.Create;

  while not DM.Query1.Eof do
  begin
    MenuItem:=DM.Query1.ToJSONObject;
    MenuItem.AddPair('MEN_FILHOS',MenuFilhos(DM, DM.Query1.FieldByName('MEN_CODIGO').AsInteger,'1',Empresa,CodigoUsuario));
    Listagem.Add(MenuItem);
    DM.Query1.Next;
  end;

  if not DM.TBUsuarios.IsEmpty then
  begin
    //menu usuario.
    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select '+Campos+' from MENU where MEN_PAI=0 and MEN_TIPO=''U'' order by MEN_ORDEM');
    DM.Query1.Open;
    DM.Query1.First;
    while not DM.Query1.Eof do
    begin
      MenuItem:=DM.Query1.ToJSONObject;
      MenuItem.AddPair('MEN_FILHOS',MenuFilhos(DM, DM.Query1.FieldByName('MEN_CODIGO').AsInteger,'U'));
      Listagem.Add(MenuItem);
      DM.Query1.Next;
    end;

    //menu admin.
    if DM.TBUsuariosUSU_ADMIN.Value='S' then
    begin
      DM.Query1.Close;
      DM.Query1.SQL.Clear;
      DM.Query1.SQL.Add('select '+Campos+' from MENU where MEN_PAI=0 and MEN_TIPO=''A'' order by MEN_ORDEM');
      DM.Query1.Open;
      DM.Query1.First;
      while not DM.Query1.Eof do
      begin
        MenuItem:=DM.Query1.ToJSONObject;
        MenuItem.AddPair('MEN_FILHOS',MenuFilhos(DM, DM.Query1.FieldByName('MEN_CODIGO').AsInteger,'A'));
        Listagem.Add(MenuItem);
        DM.Query1.Next;
      end;
    end;

    //menu gestor.
    if DM.TBUsuariosUSU_GESTOR.Value='S' then
    begin
      DM.Query1.Close;
      DM.Query1.SQL.Clear;
      DM.Query1.SQL.Add('select '+Campos+' from MENU where MEN_PAI=0 and MEN_TIPO=''G'' order by MEN_ORDEM');
      DM.Query1.Open;
      DM.Query1.First;
      while not DM.Query1.Eof do
      begin
        MenuItem:=DM.Query1.ToJSONObject;
        MenuItem.AddPair('MEN_FILHOS',MenuFilhos(DM, DM.Query1.FieldByName('MEN_CODIGO').AsInteger,'G'));
        Listagem.Add(MenuItem);
        DM.Query1.Next;
      end;
    end;

  end;

  Retorno:=TJSONObject.Create;
  Retorno.AddPair('erro','N');
  Retorno.AddPair('msg',Listagem);
  //Retorno.AddPair('msg',DM.Query1.ToJSONArray);
  //Retorno.AddPair('q',Usuario);
  Result:=Retorno;
end;

function MenuFilhos(DM: TDMAngus; MenuPai: Integer; Tipo: String='1'; Empresa: String=''; Usuario: Integer=0): TJSONArray;
//no menu normal (tipo 1), filtra pelos modulos da Empresa (EMP_HASH) como o Listar.
//com erro na consulta, loga e devolve o que ja tinha (o item fica sem os filhos, mas o menu abre).
var Listagem: TJSONArray;
  MenuItem: TJSONObject;
  Query: TFDQuery;
begin
  Listagem:=TJSONArray.Create;
  Query:=TFDQuery.Create(nil);
  try
    try
      Query.Connection:=DM.FDConnection1;
      Query.SQL.Clear;
      if Tipo='1' then
      begin
        Query.SQL.Add('select '+Campos+' from MENU where MEN_PAI=:pai and MEN_TIPO=:tipo'+FiltroModulo+' order by MEN_ORDEM');
        Query.ParamByName('empresa').AsString:=Empresa;
        Query.ParamByName('usuario').AsInteger:=Usuario;
      end else
      Query.SQL.Add('select '+Campos+' from MENU where MEN_PAI=:pai and MEN_TIPO=:tipo order by MEN_ORDEM');
      Query.ParamByName('pai').AsInteger:=MenuPai;
      Query.ParamByName('tipo').AsString:=Tipo;
      Query.Open;
      Query.First;

      while not Query.Eof do
      begin
        MenuItem:=Query.ToJSONObject;
        MenuItem.AddPair('MEN_FILHOS',MenuFilhos(DM,Query.FieldByName('MEN_CODIGO').AsInteger,Tipo,Empresa,Usuario));
        Listagem.Add(MenuItem);
        Query.Next;
      end;
      Query.Close;
    except on ex:Exception do
      FormMain.Logar(PrefixLog+'(menu) filhos do item '+MenuPai.ToString+': '+ex.Message);
    end;
  finally
    FreeAndNil(Query);
  end;
  Result:=Listagem;
end;

function UsuarioToken(Req: THorseRequest): Integer;
//USU_CODIGO do usuario logado.
var Usuario: TJSONObject;
begin
  Result:=0;
  Usuario:=GetUserFromToken(Req);
  try
    if Assigned(Usuario) then
    Usuario.TryGetValue<Integer>('USU_CODIGO',Result);
  finally
    FreeAndNil(Usuario);
  end;
end;

function ListaFavoritos(DM: TDMAngus; Usuario: Integer): TJSONArray;
//MEN_CODIGO dos favoritos do usuario, na ordem em que foram marcados. O Angus mostra so os que estao no menu da empresa.
begin
  Result:=TJSONArray.Create;
  DM.TBUsuariosFavoritos.Close;
  DM.TBUsuariosFavoritos.ParamByName('usuario').AsInteger:=Usuario;
  DM.TBUsuariosFavoritos.Open;
  while not DM.TBUsuariosFavoritos.Eof do
  begin
    Result.Add(DM.TBUsuariosFavoritosUSF_MENU.Value);
    DM.TBUsuariosFavoritos.Next;
  end;
  DM.TBUsuariosFavoritos.Close;
end;

function Favoritos(DM: TDMAngus; Req: THorseRequest): TJSONObject;
//telas favoritas do usuario logado (pagina inicial do Angus).
begin
  try
    Result:=TJSONObject.Create;
    Result.AddPair('erro','N');
    Result.AddPair('msg',ListaFavoritos(DM,UsuarioToken(Req)));
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(favoritos) exception: '+ex.Message);
      Result:=TJSONObject.Create;
      Result.AddPair('erro','S');
      Result.AddPair('token','valido');
      Result.AddPair('msg',ex.Message);
    end;
  end;
end;

function Favoritar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
//MEN_CODIGO + FAVORITO (S marca, N desmarca). Devolve a lista da op favoritos.
var
  Usuario, Codigo, Ordem: Integer;
  Marcar, Achou: Boolean;
begin
  try
    Usuario:=UsuarioToken(Req);
    Codigo:=SoNumeros(Req.ContentFields.Field('MEN_CODIGO').AsString);
    Obrigatorio(Codigo.ToString,'Item do menu','0');
    Marcar:=San(Req.ContentFields.Field('FAVORITO').AsString)='S';
    FormMain.Logar(PrefixLog+'(favoritar) usuario '+Usuario.ToString+', menu '+Codigo.ToString+' = '+BoolToStr(Marcar,True));

    DM.TBUsuariosFavoritos.Close;
    DM.TBUsuariosFavoritos.ParamByName('usuario').AsInteger:=Usuario;
    DM.TBUsuariosFavoritos.Open;

    //proxima ordem e se o item ja e favorito.
    Ordem:=0;
    Achou:=False;
    while not DM.TBUsuariosFavoritos.Eof do
    begin
      if DM.TBUsuariosFavoritosUSF_ORDEM.AsInteger>Ordem then
      Ordem:=DM.TBUsuariosFavoritosUSF_ORDEM.AsInteger;
      if DM.TBUsuariosFavoritosUSF_MENU.Value=Codigo then
      Achou:=True;
      DM.TBUsuariosFavoritos.Next;
    end;

    if Marcar and not Achou then
    begin
      if DM.TBUsuariosFavoritos.RecordCount>=MaxFavoritos then
      raise Exception.Create('Limite de '+MaxFavoritos.ToString+' favoritos. Desmarque algum antes.');

      DM.Query1.Close;
      DM.Query1.SQL.Text:='select count(*) as QTDE from MENU where MEN_CODIGO=:codigo and coalesce(MEN_LINK,'''')<>''''';
      DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
      DM.Query1.Open;
      if DM.Query1.FieldByName('QTDE').AsInteger=0 then
      raise Exception.Create('Item do menu não encontrado.');
      DM.Query1.Close;

      DM.TBUsuariosFavoritos.Insert;
      DM.TBUsuariosFavoritosUSF_USUARIO.Value:=Usuario;
      DM.TBUsuariosFavoritosUSF_MENU.Value:=Codigo;
      DM.TBUsuariosFavoritosUSF_ORDEM.Value:=Ordem+1;
      DM.TBUsuariosFavoritosUSF_DTCADASTRO.Value:=Date;
      DM.TBUsuariosFavoritosUSF_HRCADASTRO.Value:=Time;
      DM.TBUsuariosFavoritos.Post;
    end else
    if (not Marcar) and Achou then
    begin
      if DM.TBUsuariosFavoritos.Locate('USF_MENU',Codigo,[]) then
      DM.TBUsuariosFavoritos.Delete;
    end;
    DM.TBUsuariosFavoritos.Close;

    Result:=TJSONObject.Create;
    Result.AddPair('erro','N');
    Result.AddPair('msg',ListaFavoritos(DM,Usuario));
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(favoritar) exception: '+ex.Message);
      Result:=TJSONObject.Create;
      Result.AddPair('erro','S');
      Result.AddPair('token','valido');
      Result.AddPair('msg',ex.Message);
    end;
  end;
end;

end.
