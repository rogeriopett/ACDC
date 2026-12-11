//Atualizacoes:
//2026.11.29 - Criado: controle de acessos do Angus por rota + op (tabelas FUNCOES e ACESSOS do angus.fdb).
//2026.11.29 - SincronizarFuncoes: DM criado dentro do try (falha na conexao nao pode impedir o Listen do servidor).
//2026.11.29 - ExigirAdmin: as rotas do admin de acessos e perfis so atendem USU_ADMIN='S'.
//2026.11.30 - VerificarEmpresa: toda rota /firenet/* exige que o usuario tenha acesso liberado a empresa (USUEMP), inclusive as ops livres.
//2026.12.02 - VendedorDoUsuario: vendedor do usuario na empresa da requisicao (USUEMP.USE_VENDEDOR).
//2026.12.10 - Modulos: RegistrarModulo liga uma rota a um modulo (MODULOS do angus.fdb); o VerificarAcesso barra todas as ops da rota
//             (inclusive as livres) quando a empresa nao tem o modulo habilitado (EMPRESASMODULOS) ou o modulo esta inativo.
//2026.12.10 - TemAcesso e EmpresaTemModulo: as mesmas regras do VerificarAcesso/VerificarModulo, sem erro (pagina inicial do Angus).
//2026.12.11 - VerificarAdmin: toda rota /admin/* exige USU_ADMIN='S' (antes so as units que chamavam o ExigirAdmin conferiam;
//             as outras atendiam qualquer usuario logado, e o /admin/usuarios deixava gravar o USU_ADMIN).
unit Acessos;

//##############################################################################
// Controle de acessos do Angus.                                              //
// Cada unit de rota declara no RegistrarRotas as operacoes controladas:      //
//   RegistrarFuncao('firenet/clientes','limite','Clientes','Alterar limite');//
// A op que nao for registrada fica livre (ex.: localizar, parametros).       //
// Ao iniciar o servidor, SincronizarFuncoes grava o catalogo na FUNCOES:     //
// insere as novas, atualiza tela/descricao e inativa as que sairam do codigo.//
// Na primeira carga (FUNCOES vazia) libera tudo para quem ja esta no USUEMP. //
// Depois disso, funcao nova fica bloqueada ate ser liberada no admin.        //
// O Privado (Main.pas) chama VerificarAcesso depois de validar o token.      //
// Em /firenet/*, o VerificarEmpresa antes confere o usuario x empresa.     //
//##############################################################################

interface

uses Horse, System.SysUtils, System.JSON, System.Generics.Collections;

type
  TFuncao = record
    Rota, Op, Tela, Descricao: String;
  end;

const
  //codigos da tabela MODULOS do angus.fdb (cadastro em /admin/modulos). O basico nao e registrado nas rotas.
  MODULO_BASICO=100;
  MODULO_CLINICA=400;

procedure RegistrarFuncao(const Rota, Op, Tela, Descricao: String);
procedure RegistrarModulo(const Rota: String; Modulo: Integer);
function RotasDoModulo(Modulo: Integer): String;
procedure SincronizarFuncoes;
procedure VerificarEmpresa(Req: THorseRequest; Res: THorseResponse);
procedure VerificarAcesso(Req: THorseRequest; Res: THorseResponse);
procedure ExigirAdmin(Req: THorseRequest);
function VendedorDoUsuario(Req: THorseRequest): Integer;
function TemAcesso(Req: THorseRequest; const Rota, Op: String): Boolean;
function EmpresaTemModulo(Req: THorseRequest; Modulo: Integer): Boolean;

implementation
uses Main, Funcoes, DataModAngus, System.StrUtils;

const
  PrefixLog='ACESSOS: '; //na implementation, para nao conflitar com o PrefixLog das units de rota que usam esta.

var
  ListaFuncoes: TDictionary<String,TFuncao>; //chave: rota|op.
  ListaModulos: TDictionary<String,Integer>; //chave: rota; valor: MOD_CODIGO.

function Chave(const Rota, Op: String): String;
begin
  Result:=LowerCase(Rota)+'|'+Op; //a op diferencia maiusculas (igual ao VerificarOperacao das rotas).
end;

procedure RegistrarFuncao(const Rota, Op, Tela, Descricao: String);
var Funcao: TFuncao;
begin
  Funcao.Rota:=LowerCase(Rota);
  Funcao.Op:=Op;
  Funcao.Tela:=Tela;
  Funcao.Descricao:=Descricao;
  ListaFuncoes.AddOrSetValue(Chave(Rota,Op),Funcao);
end;

procedure RegistrarModulo(const Rota: String; Modulo: Integer);
//a rota inteira (todas as ops) so atende as empresas com o modulo habilitado.
begin
  ListaModulos.AddOrSetValue(LowerCase(Rota),Modulo);
end;

function RotasDoModulo(Modulo: Integer): String;
//rotas ligadas ao modulo, separadas por virgula (o admin nao exclui modulo em uso).
var Par: TPair<String,Integer>;
begin
  Result:='';
  for Par in ListaModulos do
  if Par.Value=Modulo then
  Result:=Result+IfThen(Result<>'',', ','')+Par.Key;
end;

procedure SincronizarFuncoes;
var
  DM: TDMAngus;
  Funcao: TFuncao;
  Inativar: TList<Integer>;
  Codigo, Novas, Alteradas: Integer;
  PrimeiraCarga: Boolean;
begin
  DM:=nil;
  Inativar:=TList<Integer>.Create;
  Novas:=0;
  Alteradas:=0;
  try
    try
      //o DataModuleCreate ja conecta: dentro do try, para uma falha aqui so ir para o log e o servidor subir mesmo assim.
      DM:=TDMAngus.Create(nil);
      DM.TRQuery1.StartTransaction;

      //FUNCOES vazia = primeira carga.
      DM.Query1.Close;
      DM.Query1.SQL.Text:='select count(*) as QTDE from FUNCOES';
      DM.Query1.Open;
      PrimeiraCarga:=DM.Query1.FieldByName('QTDE').AsInteger=0;
      DM.Query1.Close;

      //insere as novas e atualiza as alteradas (ou reativa as que voltaram ao codigo).
      for Funcao in ListaFuncoes.Values do
      begin
        DM.Query1.Close;
        DM.Query1.SQL.Text:='select FUN_CODIGO, FUN_TELA, FUN_DESCRICAO, FUN_STATUS from FUNCOES where FUN_ROTA=:rota and FUN_OP=:op';
        DM.Query1.ParamByName('rota').AsString:=Funcao.Rota;
        DM.Query1.ParamByName('op').AsString:=Funcao.Op;
        DM.Query1.Open;

        if DM.Query1.IsEmpty then
        begin
          DM.Query1.Close;
          DM.Query1.SQL.Text:=
            'insert into FUNCOES (FUN_CODIGO, FUN_ROTA, FUN_OP, FUN_TELA, FUN_DESCRICAO, FUN_STATUS, '+
            'FUN_DTCADASTRO, FUN_HRCADASTRO, FUN_DTATUALIZACAO, FUN_HRATUALIZACAO) '+
            'values (gen_id(GEN_FUNCOES,1), :rota, :op, :tela, :descricao, ''A'', :data, :hora, :data, :hora)';
          DM.Query1.ParamByName('rota').AsString:=Funcao.Rota;
          DM.Query1.ParamByName('op').AsString:=Funcao.Op;
          DM.Query1.ParamByName('tela').AsString:=Funcao.Tela;
          DM.Query1.ParamByName('descricao').AsString:=Funcao.Descricao;
          DM.Query1.ParamByName('data').AsDate:=Date;
          DM.Query1.ParamByName('hora').AsTime:=Time;
          DM.Query1.ExecSQL;
          Inc(Novas);
        end else
        if (DM.Query1.FieldByName('FUN_TELA').AsString<>Funcao.Tela) or
           (DM.Query1.FieldByName('FUN_DESCRICAO').AsString<>Funcao.Descricao) or
           (DM.Query1.FieldByName('FUN_STATUS').AsString<>'A') then
        begin
          Codigo:=DM.Query1.FieldByName('FUN_CODIGO').AsInteger;
          DM.Query1.Close;
          DM.Query1.SQL.Text:=
            'update FUNCOES set FUN_TELA=:tela, FUN_DESCRICAO=:descricao, FUN_STATUS=''A'', '+
            'FUN_DTATUALIZACAO=:data, FUN_HRATUALIZACAO=:hora where FUN_CODIGO=:codigo';
          DM.Query1.ParamByName('tela').AsString:=Funcao.Tela;
          DM.Query1.ParamByName('descricao').AsString:=Funcao.Descricao;
          DM.Query1.ParamByName('data').AsDate:=Date;
          DM.Query1.ParamByName('hora').AsTime:=Time;
          DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
          DM.Query1.ExecSQL;
          Inc(Alteradas);
        end;
        DM.Query1.Close;
      end;

      //inativa as que sairam do codigo (os acessos ficam guardados, caso a funcao volte).
      DM.Query1.Close;
      DM.Query1.SQL.Text:='select FUN_CODIGO, FUN_ROTA, FUN_OP from FUNCOES where FUN_STATUS=''A''';
      DM.Query1.Open;
      while not DM.Query1.Eof do
      begin
        if not ListaFuncoes.ContainsKey(Chave(DM.Query1.FieldByName('FUN_ROTA').AsString,DM.Query1.FieldByName('FUN_OP').AsString)) then
        Inativar.Add(DM.Query1.FieldByName('FUN_CODIGO').AsInteger);
        DM.Query1.Next;
      end;
      DM.Query1.Close;

      for Codigo in Inativar do
      begin
        DM.Query1.SQL.Text:='update FUNCOES set FUN_STATUS=''I'', FUN_DTATUALIZACAO=:data, FUN_HRATUALIZACAO=:hora where FUN_CODIGO=:codigo';
        DM.Query1.ParamByName('data').AsDate:=Date;
        DM.Query1.ParamByName('hora').AsTime:=Time;
        DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
        DM.Query1.ExecSQL;
      end;

      //primeira carga: libera tudo para quem ja tem acesso as empresas, para ninguem ficar travado na implantacao.
      if PrimeiraCarga then
      begin
        DM.Query1.SQL.Text:=
          'insert into ACESSOS (ACE_USUARIO, ACE_EMPRESA, ACE_FUNCAO, ACE_ACESSO) '+
          'select USE_USUARIO, USE_EMPRESA, FUN_CODIGO, ''S'' from USUEMP cross join FUNCOES';
        DM.Query1.ExecSQL;
      end;

      DM.TRQuery1.Commit;
      FormMain.Logar(PrefixLog+'Sincronizou funcoes: '+ListaFuncoes.Count.ToString+' registradas, '+
        Novas.ToString+' novas, '+Alteradas.ToString+' alteradas, '+Inativar.Count.ToString+' inativadas'+
        IfThen(PrimeiraCarga,' (primeira carga: tudo liberado para os usuarios atuais).','.'));
    except on ex:Exception do
      begin
        FormMain.Logar(PrefixLog+'(sincronizar) exception: '+ex.Message);
        try
          if Assigned(DM) and DM.TRQuery1.Active then
          DM.TRQuery1.Rollback;
        except
        end;
      end;
    end;
  finally
    FreeAndNil(Inativar);
    FreeAndNil(DM);
  end;
end;

procedure VerificarAdmin(Req: THorseRequest; Res: THorseResponse);
//rotas /admin/*: o usuario do token precisa ser administrador (USU_ADMIN='S').
//O GetUserFromToken le o USUARIOS na base, entao tirar o admin vale na hora, sem esperar o token vencer.
var
  Usuario: TJSONObject;
  Admin, Erro: String;
  CodigoUsuario: Integer;
begin
  Admin:='';
  Erro:='';
  CodigoUsuario:=0;
  try
    Usuario:=GetUserFromToken(Req);
    try
      if Assigned(Usuario) then
      begin
        Usuario.TryGetValue<String>('USU_ADMIN',Admin);
        Usuario.TryGetValue<Integer>('USU_CODIGO',CodigoUsuario);
      end;
    finally
      FreeAndNil(Usuario);
    end;
  except on ex:Exception do
    Erro:=ex.Message;
  end;

  if Erro<>'' then
  begin
    FormMain.Logar(PrefixLog+'(admin) exception: '+Erro);
    Res.Send(
      TJSONObject.Create
        .AddPair('erro', 'S')
        .AddPair('token', 'valido')
        .AddPair('msg', 'Não foi possível verificar o acesso. '+Erro)
      ).Status(500);
    raise EHorseCallbackInterrupted.Create;
  end;

  if Admin<>'S' then
  begin
    FormMain.Logar(PrefixLog+'Acesso ao admin negado: usuario '+CodigoUsuario.ToString+', '+Req.PathInfo);
    Res.Send(
      TJSONObject.Create
        .AddPair('erro', 'S')
        .AddPair('token', 'valido')
        .AddPair('msg', 'Acesso não permitido: somente administradores.')
      ).Status(403);
    raise EHorseCallbackInterrupted.Create;
  end;
end;

procedure VerificarEmpresa(Req: THorseRequest; Res: THorseResponse);
//o usuario do token precisa ter acesso liberado a empresa da requisicao (USUEMP), como no login:
//USE_ACESSO='S' e EMP_STATUS='A'. Vale para toda rota /firenet/*, inclusive as ops livres (listar, localizar...).
//Sem isso, quem conhecesse o EMP_HASH de outra empresa conseguiria ler a base dela.
var
  DM: TDMAngus;
  Usuario: TJSONObject;
  Empresa, Erro: String;
  CodigoUsuario: Integer;
  Liberado: Boolean;
begin
  Empresa:=San(Req.ContentFields.Field('empresa').AsString);
  if Empresa='' then
  Exit; //sem empresa a rota ja recusa ("Empresa nao informada.").

  Liberado:=False;
  Erro:='';
  CodigoUsuario:=0;
  try
    Usuario:=GetUserFromToken(Req);
    try
      if Assigned(Usuario) then
      CodigoUsuario:=Usuario.GetValue<Integer>('USU_CODIGO');
    finally
      FreeAndNil(Usuario);
    end;

    DM:=TDMAngus.Create(nil);
    try
      DM.Query1.Close;
      DM.Query1.SQL.Text:=
        'select count(*) as QTDE from USUEMP '+
        'inner join EMPRESAS on USE_EMPRESA=EMP_CODIGO '+
        'where USE_USUARIO=:usuario and EMP_HASH=:empresa and USE_ACESSO=''S'' and EMP_STATUS=''A''';
      DM.Query1.ParamByName('usuario').AsInteger:=CodigoUsuario;
      DM.Query1.ParamByName('empresa').AsString:=Empresa;
      DM.Query1.Open;
      Liberado:=DM.Query1.FieldByName('QTDE').AsInteger>0;
      DM.Query1.Close;
    finally
      FreeAndNil(DM);
    end;
  except on ex:Exception do
    Erro:=ex.Message;
  end;

  if Erro<>'' then
  begin
    FormMain.Logar(PrefixLog+'(empresa) exception: '+Erro);
    Res.Send(
      TJSONObject.Create
        .AddPair('erro', 'S')
        .AddPair('token', 'valido')
        .AddPair('msg', 'Não foi possível verificar o acesso à empresa. '+Erro)
      ).Status(500);
    raise EHorseCallbackInterrupted.Create;
  end;

  if not Liberado then
  begin
    FormMain.Logar(PrefixLog+'Acesso a empresa negado: usuario '+CodigoUsuario.ToString+', empresa '+Empresa+', '+Req.PathInfo);
    Res.Send(
      TJSONObject.Create
        .AddPair('erro', 'S')
        .AddPair('token', 'valido')
        .AddPair('msg', 'Acesso não permitido a esta empresa.')
      ).Status(403);
    raise EHorseCallbackInterrupted.Create;
  end;
end;

procedure VerificarModulo(Req: THorseRequest; Res: THorseResponse; const Rota: String);
//rota ligada a um modulo (RegistrarModulo): a empresa precisa ter o modulo habilitado (EMM_ACESSO='S', so a Runtime altera)
//e o modulo precisa estar ativo. Vale para todas as ops da rota, inclusive as livres (listar, localizar...).
var
  DM: TDMAngus;
  Empresa, Erro: String;
  Modulo: Integer;
  Liberado: Boolean;
begin
  if not ListaModulos.TryGetValue(Rota,Modulo) then
  Exit;

  Empresa:=San(Req.ContentFields.Field('empresa').AsString);
  if Empresa='' then
  Exit; //sem empresa a rota ja recusa ("Empresa nao informada.").

  Liberado:=False;
  Erro:='';
  try
    DM:=TDMAngus.Create(nil);
    try
      DM.Query1.Close;
      DM.Query1.SQL.Text:=
        'select count(*) as QTDE from EMPRESASMODULOS '+
        'inner join EMPRESAS on EMM_EMPRESA=EMP_CODIGO '+
        'inner join MODULOS on EMM_MODULO=MOD_CODIGO '+
        'where EMP_HASH=:empresa and EMM_MODULO=:modulo and EMM_ACESSO=''S'' and MOD_STATUS=''A''';
      DM.Query1.ParamByName('empresa').AsString:=Empresa;
      DM.Query1.ParamByName('modulo').AsInteger:=Modulo;
      DM.Query1.Open;
      Liberado:=DM.Query1.FieldByName('QTDE').AsInteger>0;
      DM.Query1.Close;
    finally
      FreeAndNil(DM);
    end;
  except on ex:Exception do
    Erro:=ex.Message;
  end;

  if Erro<>'' then
  begin
    FormMain.Logar(PrefixLog+'(modulo) exception: '+Erro);
    Res.Send(
      TJSONObject.Create
        .AddPair('erro', 'S')
        .AddPair('token', 'valido')
        .AddPair('msg', 'Não foi possível verificar o módulo da empresa. '+Erro)
      ).Status(500);
    raise EHorseCallbackInterrupted.Create;
  end;

  if not Liberado then
  begin
    FormMain.Logar(PrefixLog+'Modulo nao habilitado: empresa '+Empresa+', modulo '+Modulo.ToString+', '+Rota);
    Res.Send(
      TJSONObject.Create
        .AddPair('erro', 'S')
        .AddPair('token', 'valido')
        .AddPair('msg', 'Módulo não habilitado para esta empresa. Fale com a Runtime.')
      ).Status(403);
    raise EHorseCallbackInterrupted.Create;
  end;
end;

procedure VerificarAcesso(Req: THorseRequest; Res: THorseResponse);
var
  DM: TDMAngus;
  Funcao: TFuncao;
  Usuario: TJSONObject;
  Rota, Op, Empresa, Erro: String;
  CodigoUsuario: Integer;
  Liberado: Boolean;
begin
  //so as rotas da base da empresa (/firenet/*) e as ops registradas sao controladas.
  Rota:=LowerCase(Req.PathInfo);
  while Rota.StartsWith('/') do
  Delete(Rota,1,1);

  //rotas do admin: so administradores (USU_ADMIN='S'), em todas as ops.
  if Rota.StartsWith('admin/') then
  begin
    VerificarAdmin(Req, Res);
    Exit;
  end;

  if not Rota.StartsWith('firenet/') then
  Exit;

  //o usuario precisa ter acesso a empresa (USUEMP), mesmo nas ops livres.
  VerificarEmpresa(Req, Res);

  //rota de um modulo: a empresa precisa ter o modulo habilitado, mesmo nas ops livres.
  VerificarModulo(Req, Res, Rota);

  Op:=San(Req.ContentFields.Field('op').AsString);
  if not ListaFuncoes.TryGetValue(Chave(Rota,Op),Funcao) then
  Exit;

  Liberado:=False;
  Erro:='';
  CodigoUsuario:=0;
  try
    Empresa:=San(Req.ContentFields.Field('empresa').AsString);

    Usuario:=GetUserFromToken(Req);
    try
      if Assigned(Usuario) then
      CodigoUsuario:=Usuario.GetValue<Integer>('USU_CODIGO');
    finally
      FreeAndNil(Usuario);
    end;

    DM:=TDMAngus.Create(nil);
    try
      DM.Query1.Close;
      DM.Query1.SQL.Text:=
        'select ACE_ACESSO from ACESSOS '+
        'inner join FUNCOES on ACE_FUNCAO=FUN_CODIGO '+
        'inner join EMPRESAS on ACE_EMPRESA=EMP_CODIGO '+
        'where ACE_USUARIO=:usuario and EMP_HASH=:empresa and FUN_ROTA=:rota and FUN_OP=:op';
      DM.Query1.ParamByName('usuario').AsInteger:=CodigoUsuario;
      DM.Query1.ParamByName('empresa').AsString:=Empresa;
      DM.Query1.ParamByName('rota').AsString:=Funcao.Rota;
      DM.Query1.ParamByName('op').AsString:=Funcao.Op;
      DM.Query1.Open;
      Liberado:=DM.Query1.FieldByName('ACE_ACESSO').AsString='S'; //sem registro = bloqueado.
      DM.Query1.Close;
    finally
      FreeAndNil(DM);
    end;
  except on ex:Exception do
    Erro:=ex.Message;
  end;

  if Erro<>'' then
  begin
    FormMain.Logar(PrefixLog+'(verificar) exception: '+Erro);
    Res.Send(
      TJSONObject.Create
        .AddPair('erro', 'S')
        .AddPair('token', 'valido')
        .AddPair('msg', 'Não foi possível verificar o acesso. '+Erro)
      ).Status(500);
    raise EHorseCallbackInterrupted.Create;
  end;

  if not Liberado then
  begin
    FormMain.Logar(PrefixLog+'Acesso negado: usuario '+CodigoUsuario.ToString+', empresa '+Empresa+', '+Rota+' op='+Op);
    Res.Send(
      TJSONObject.Create
        .AddPair('erro', 'S')
        .AddPair('token', 'valido')
        .AddPair('msg', 'Acesso não permitido: '+Funcao.Tela+' - '+Funcao.Descricao+'.')
      ).Status(403);
    raise EHorseCallbackInterrupted.Create;
  end;
end;

procedure ExigirAdmin(Req: THorseRequest);
var
  Usuario: TJSONObject;
  Admin: String;
begin
  Admin:='';
  Usuario:=GetUserFromToken(Req);
  try
    if Assigned(Usuario) then
    Usuario.TryGetValue<String>('USU_ADMIN',Admin);
  finally
    FreeAndNil(Usuario);
  end;
  if Admin<>'S' then
  raise Exception.Create('Somente administradores podem alterar os acessos.');
end;

function VendedorDoUsuario(Req: THorseRequest): Integer;
//vendedor do usuario do token na empresa da requisicao (campo empresa = EMP_HASH): USUEMP.USE_VENDEDOR, 0 = nao e vendedor.
//O cadastro do vendedor fica na base da empresa (sem FK): quem usa confere se ele existe e esta ativo.
var
  DM: TDMAngus;
  Usuario: TJSONObject;
  CodigoUsuario: Integer;
begin
  CodigoUsuario:=0;
  Usuario:=GetUserFromToken(Req);
  try
    if Assigned(Usuario) then
    CodigoUsuario:=Usuario.GetValue<Integer>('USU_CODIGO');
  finally
    FreeAndNil(Usuario);
  end;

  DM:=TDMAngus.Create(nil);
  try
    DM.Query1.Close;
    DM.Query1.SQL.Text:=
      'select USE_VENDEDOR from USUEMP '+
      'inner join EMPRESAS on USE_EMPRESA=EMP_CODIGO '+
      'where USE_USUARIO=:usuario and EMP_HASH=:empresa';
    DM.Query1.ParamByName('usuario').AsInteger:=CodigoUsuario;
    DM.Query1.ParamByName('empresa').AsString:=San(Req.ContentFields.Field('empresa').AsString);
    DM.Query1.Open;
    Result:=DM.Query1.FieldByName('USE_VENDEDOR').AsInteger; //nulo = 0.
    DM.Query1.Close;
  finally
    FreeAndNil(DM);
  end;
end;

function TemAcesso(Req: THorseRequest; const Rota, Op: String): Boolean;
//mesma regra do VerificarAcesso, sem devolver erro: a op nao registrada e livre; a registrada precisa de ACE_ACESSO='S'
//para o usuario do token na empresa da requisicao. Serve para a rota mostrar ou esconder uma parte da resposta.
var
  DM: TDMAngus;
  Funcao: TFuncao;
  Usuario: TJSONObject;
  CodigoUsuario: Integer;
begin
  if not ListaFuncoes.TryGetValue(Chave(Rota,Op),Funcao) then
  Exit(True);

  CodigoUsuario:=0;
  Usuario:=GetUserFromToken(Req);
  try
    if Assigned(Usuario) then
    CodigoUsuario:=Usuario.GetValue<Integer>('USU_CODIGO');
  finally
    FreeAndNil(Usuario);
  end;

  DM:=TDMAngus.Create(nil);
  try
    DM.Query1.Close;
    DM.Query1.SQL.Text:=
      'select ACE_ACESSO from ACESSOS '+
      'inner join FUNCOES on ACE_FUNCAO=FUN_CODIGO '+
      'inner join EMPRESAS on ACE_EMPRESA=EMP_CODIGO '+
      'where ACE_USUARIO=:usuario and EMP_HASH=:empresa and FUN_ROTA=:rota and FUN_OP=:op';
    DM.Query1.ParamByName('usuario').AsInteger:=CodigoUsuario;
    DM.Query1.ParamByName('empresa').AsString:=San(Req.ContentFields.Field('empresa').AsString);
    DM.Query1.ParamByName('rota').AsString:=Funcao.Rota;
    DM.Query1.ParamByName('op').AsString:=Funcao.Op;
    DM.Query1.Open;
    Result:=DM.Query1.FieldByName('ACE_ACESSO').AsString='S'; //sem registro = bloqueado.
    DM.Query1.Close;
  finally
    FreeAndNil(DM);
  end;
end;

function EmpresaTemModulo(Req: THorseRequest; Modulo: Integer): Boolean;
//a empresa da requisicao (campo empresa = EMP_HASH) tem o modulo habilitado e ativo (mesma regra do VerificarModulo).
var DM: TDMAngus;
begin
  DM:=TDMAngus.Create(nil);
  try
    DM.Query1.Close;
    DM.Query1.SQL.Text:=
      'select count(*) as QTDE from EMPRESASMODULOS '+
      'inner join EMPRESAS on EMM_EMPRESA=EMP_CODIGO '+
      'inner join MODULOS on EMM_MODULO=MOD_CODIGO '+
      'where EMP_HASH=:empresa and EMM_MODULO=:modulo and EMM_ACESSO=''S'' and MOD_STATUS=''A''';
    DM.Query1.ParamByName('empresa').AsString:=San(Req.ContentFields.Field('empresa').AsString);
    DM.Query1.ParamByName('modulo').AsInteger:=Modulo;
    DM.Query1.Open;
    Result:=DM.Query1.FieldByName('QTDE').AsInteger>0;
    DM.Query1.Close;
  finally
    FreeAndNil(DM);
  end;
end;

initialization
  ListaFuncoes:=TDictionary<String,TFuncao>.Create;
  ListaModulos:=TDictionary<String,Integer>.Create;

finalization
  FreeAndNil(ListaFuncoes);
  FreeAndNil(ListaModulos);

end.
