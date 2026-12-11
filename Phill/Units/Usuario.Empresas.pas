//Atualizacoes:
//2026.11.30 - Libera o objeto do GetUserFromToken no fim das funcoes que o usam (vazava memoria a cada chamada).
//2026.11.30 - Libera o objeto do GetUserFromToken depois do uso (vazava memoria a cada chamada).
//2026.12.07 - Inserir refeito: empresa ja cadastrada (mesmo CNPJ) inclui o usuario com acesso pendente e avisa o responsavel da
//             empresa (EMP_RESPONSAVEL) por e-mail; o Commit da Query2 sem a transacao iniciada dava erro depois de gravar, e o
//             ramo da empresa existente nao devolvia resposta. Devolve a listagem com o aviso.
unit Usuario.Empresas;

interface

uses Main, DataModAngus, Horse, System.SysUtils, System.JSON, DataSet.Serialize, System.Hash;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Listar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Visualizar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Atualizar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Inserir(DM: TDMAngus; Req: THorseRequest): TJSONObject;
function Excluir(DM: TDMAngus; Req: THorseRequest): TJSONObject;

const
  PrefixLog='USUARIO.EMPRESAS: ';

implementation
uses Funcoes;

procedure IncluirUsuarioEmpresa(DM: TDMAngus; Empresa, Usuario: Integer); forward;
procedure AvisarResponsavel(DM: TDMAngus; Empresa, Usuario: Integer); forward;

procedure RegistrarRotas;
begin
  THorse.Post('/usuario/empresas', VerificarOperacao);
  FormMain.Logar(PrefixLog+'Registrou rotas.');
end;

procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  DM: TDMAngus;
  Retorno: TJSONObject;
  Operacao: String;
begin
  try
    DM:=TDMAngus.Create(nil);

    Operacao:=Req.ContentFields.Field('op').AsString;

    if Operacao='listar'     then Res.Send( Listar(DM,Req)     ).Status(200) else
    if Operacao='visualizar' then Res.Send( Visualizar(DM,Req) ).Status(200) else
    if Operacao='atualizar'  then Res.Send( Atualizar(DM,Req)  ).Status(200) else
    if Operacao='inserir'    then Res.Send( Inserir(DM,Req)    ).Status(200) else
    if Operacao='excluir'    then Res.Send( Excluir(DM,Req)    ).Status(200) else
    begin
      FormMain.Logar(PrefixLog+'sem op.');
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      //Retorno.AddPair('token','valido');
      Retorno.AddPair('msg','Recurso não encontrado');
      Res.Send<TJSONObject>(Retorno).Status(404);
    end;

  finally
     FreeAndNil(DM);
  end;
end;

function Listar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
var Usuario, Retorno: TJSONObject;
begin
  Usuario:=GetUserFromToken(Req);
  try
    FormMain.Logar(PrefixLog+'(listar) USU_CODIGO: '+Usuario.GetValue<String>('USU_CODIGO'));

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select * from USUEMP left join EMPRESAS on USE_EMPRESA=EMP_CODIGO where USE_USUARIO=:codigo order by EMP_NOME');
    DM.Query1.ParamByName('codigo').AsInteger:=Usuario.GetValue<Integer>('USU_CODIGO');
  finally
    FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
  end;
  DM.Query1.Open;
  DM.Query1.FetchAll;

  Retorno:=TJSONObject.Create;
  Retorno.AddPair('erro','N');
  Retorno.AddPair('rpp',FormMain.Edit2.Text);
  Retorno.AddPair('contador',DM.Query1.RecordCount);
  Retorno.AddPair('msg',DM.Query1.ToJSONArray);

  DM.Query1.Close;
  Result:=Retorno;
end;

function Visualizar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
var
  EMP_CODIGO: String;
  Retorno: TJSONObject;
begin
  try
    EMP_CODIGO:=Req.ContentFields.Field('EMP_CODIGO').AsString;
    if EMP_CODIGO='' then
    raise Exception.Create('Código de empresa não informado.');

    FormMain.Logar(PrefixLog+'(visualizar) '+EMP_CODIGO);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select EMP_CNPJ, EMP_CODIGO, EMP_FONE1, EMP_HASH, EMP_DTATUALIZACAO, EMP_DTCADASTRO, EMP_NOME, EMP_RESPONSAVEL, '+
      'EMP_STATUS, USU_NOME from EMPRESAS '+
      'left join USUARIOS on EMP_RESPONSAVEL=USU_CODIGO where EMP_HASH=:hash order by EMP_CODIGO');
    DM.Query1.ParamByName('hash').AsString:=EMP_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Empresa não encontrada.');

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.Query1.ToJSONObject);

    Result:=Retorno;

  except on ex:exception do
    begin
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

function Atualizar(DM: TDMAngus; Req: THorseRequest): TJSONObject;
var
  EMP_CODIGO, EMP_FONE1, EMP_NOME: String;
  Retorno: TJSONObject;
begin
  try
    EMP_CODIGO:=San(Req.ContentFields.Field('EMP_CODIGO').AsString);
    EMP_FONE1:=FormatarFone(Req.ContentFields.Field('EMP_FONE1').AsString);
    EMP_NOME :=San(Req.ContentFields.Field('EMP_NOME').AsString);

    Obrigatorio(EMP_CODIGO,'Código');
    Obrigatorio(EMP_FONE1,'Fone');
    Obrigatorio(EMP_NOME,'Nome');

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select * from EMPRESAS where EMP_HASH=:hash');
    DM.Query1.ParamByName('hash').AsString:=EMP_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Empresa não encontrada.');

    FormMain.Logar(PrefixLog+'(atualizar): '+EMP_CODIGO);

    DM.TBEmpresas.Close;
    DM.TBEmpresas.ParamByName('codigo').AsInteger:=DM.Query1.FieldByName('EMP_CODIGO').AsInteger;
    DM.TBEmpresas.Open;
    DM.TBEmpresas.Edit;
    DM.TBEmpresasEMP_FONE1.Value:=EMP_FONE1;
    DM.TBEmpresasEMP_NOME.Value:=EMP_NOME;
    DM.TBEmpresas.Post;

    DM.Query1.Close;
    DM.TBEmpresas.Close;

    Result:=Visualizar(DM,Req);

  except on ex:exception do
    begin
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

function Inserir(DM: TDMAngus; Req: THorseRequest): TJSONObject;
//empresa nova: cadastra com status N e o usuario como responsavel (acesso pendente) e avisa a Runtime. Empresa que ja existe (mesmo
//CNPJ): inclui o usuario nela com o acesso pendente (USE_ACESSO='P') e avisa o responsavel da empresa (EMP_RESPONSAVEL) por e-mail.
//Devolve a listagem das empresas do usuario (Listar) com o aviso em "aviso".
var
  EMP_CNPJ, EMP_FONE1, EMP_NOME, Situacao, Aviso: String;
  EMP_CODIGO, USU_CODIGO: Integer;
  Usuario: TJSONObject;
begin
  Usuario:=nil;
  try
    EMP_CNPJ :=FormatarCPFCNPJ(Req.ContentFields.Field('EMP_CNPJ').AsString);
    EMP_FONE1:=FormatarFone(Req.ContentFields.Field('EMP_FONE1').AsString);
    EMP_NOME :=San(Req.ContentFields.Field('EMP_NOME').AsString);

    Obrigatorio(EMP_CNPJ,'CNPJ');
    Obrigatorio(EMP_FONE1,'Fone');
    Obrigatorio(EMP_NOME,'Nome');

    if not Cnpj(EMP_CNPJ) then
    raise Exception.Create('CNPJ Inválido.');

    FormMain.Logar(PrefixLog+'(inserir): '+EMP_CNPJ);
    Usuario:=GetUserFromToken(Req);
    USU_CODIGO:=Usuario.GetValue<Integer>('USU_CODIGO');

    DM.Query1.Close;
    DM.Query1.SQL.Text:='select EMP_CODIGO, EMP_NOME from EMPRESAS where EMP_CNPJ=:cnpj';
    DM.Query1.ParamByName('cnpj').AsString:=EMP_CNPJ;
    DM.Query1.Open;
    EMP_CODIGO:=DM.Query1.FieldByName('EMP_CODIGO').AsInteger;
    if EMP_CODIGO<>0 then EMP_NOME:=DM.Query1.FieldByName('EMP_NOME').AsString;
    DM.Query1.Close;

    if EMP_CODIGO<>0 then
    {$REGION 'empresa ja cadastrada no Angus: pede acesso ao responsavel'}
    begin
      DM.Query1.SQL.Text:='select USE_ACESSO from USUEMP where USE_USUARIO=:usuario and USE_EMPRESA=:empresa';
      DM.Query1.ParamByName('usuario').AsInteger:=USU_CODIGO;
      DM.Query1.ParamByName('empresa').AsInteger:=EMP_CODIGO;
      DM.Query1.Open;
      Situacao:=DM.Query1.FieldByName('USE_ACESSO').AsString;
      if not DM.Query1.IsEmpty then
      begin
        DM.Query1.Close;
        if Situacao='P' then
        raise Exception.Create('Você já pediu acesso a esta empresa. Aguarde a liberação pelo responsável.') else
        raise Exception.Create('Esta empresa já está na sua lista.');
      end;
      DM.Query1.Close;

      IncluirUsuarioEmpresa(DM,EMP_CODIGO,USU_CODIGO);
      AvisarResponsavel(DM,EMP_CODIGO,USU_CODIGO);
      Aviso:='A empresa '+EMP_NOME+' já está cadastrada no sistema. Seu pedido de acesso foi enviado ao responsável por ela e '+
             'fica pendente até ser liberado.';
    end else
    {$ENDREGION}

    {$REGION 'empresa ainda nao cadastrada: cria e avisa a Runtime'}
    begin
      DM.TBEmpresas.Close;
      DM.TBEmpresas.Open;
      DM.TBEmpresas.Insert;
      DM.TBEmpresasEMP_API.Value:='';
      DM.TBEmpresasEMP_BASEDADOS.Value:='';
      DM.TBEmpresasEMP_CNPJ.Value:=EMP_CNPJ;
      DM.TBEmpresasEMP_DTATUALIZACAO.Value:=Date;
      DM.TBEmpresasEMP_DTCADASTRO.Value:=Date;
      DM.TBEmpresasEMP_FONE1.Value:=EMP_FONE1;
      DM.TBEmpresasEMP_HASH.Value:='';
      DM.TBEmpresasEMP_HRATUALIZACAO.Value:=Time;
      DM.TBEmpresasEMP_HRCADASTRO.Value:=Time;
      DM.TBEmpresasEMP_NOME.Value:=EMP_NOME;
      DM.TBEmpresasEMP_RESPONSAVEL.Value:=USU_CODIGO;
      DM.TBEmpresasEMP_STATUS.Value:='N'; //nova.
      DM.TBEmpresas.Post;
      EMP_CODIGO:=DM.TBEmpresasEMP_CODIGO.Value;

      DM.TBEmpresas.Edit;
      DM.TBEmpresasEMP_HASH.Value:=THashMD5.GetHashString('EMP_'+EMP_CODIGO.ToString);
      DM.TBEmpresas.Post;
      DM.TBEmpresas.Close;

      IncluirUsuarioEmpresa(DM,EMP_CODIGO,USU_CODIGO);

      //o e-mail nao interrompe o cadastro: a empresa ja foi gravada.
      try
        EnviarEmailAngus(DM,'rogerio@pett.com.br','','Nova empresa cadastrada no Angus.',
          'Empresa: '+EMP_CODIGO.ToString+' - '+EMP_NOME+'<br/><br/>'+
          'Usuário: '+USU_CODIGO.ToString+' - '+Usuario.GetValue<String>('USU_NOME','')+'<br/><br/>');
      except on ex:Exception do
        FormMain.Logar(PrefixLog+'(inserir) e-mail da empresa nova: '+ex.Message);
      end;
      Aviso:='Empresa cadastrada. Ela fica em processo de criação até ser liberada pela Runtime.';
    end;
    {$ENDREGION}

    FreeAndNil(Usuario);
    Result:=Listar(DM,Req);
    Result.AddPair('aviso',Aviso);

  except on ex:exception do
    begin
      FormMain.Logar(PrefixLog+'(inserir) exception: '+ex.Message);
      Result:=TJSONObject.Create;
      Result.AddPair('erro','S');
      Result.AddPair('token','valido');
      Result.AddPair('msg',ex.Message);
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Excluir(DM: TDMAngus; Req: THorseRequest): TJSONObject;
begin
  //ainda nao disponível.
end;

//###### AUXILIARES #######

procedure IncluirUsuarioEmpresa(DM: TDMAngus; Empresa, Usuario: Integer);
//vinculo usuario x empresa com o acesso pendente (P), numa transacao propria da Query2 (antes o Commit era chamado sem a transacao
//ter sido iniciada, e dava erro depois de gravar).
begin
  DM.Query2.Close;
  DM.Query2.SQL.Text:='insert into USUEMP (USE_EMPRESA, USE_USUARIO, USE_ACESSO) values (:empresa, :usuario, ''P'')';
  DM.Query2.ParamByName('empresa').AsInteger:=Empresa;
  DM.Query2.ParamByName('usuario').AsInteger:=Usuario;
  if DM.TRQuery2.Active then DM.TRQuery2.Commit;
  DM.TRQuery2.StartTransaction;
  try
    DM.Query2.ExecSQL;
    DM.TRQuery2.Commit;
  except
    DM.TRQuery2.Rollback;
    raise;
  end;
end;

procedure AvisarResponsavel(DM: TDMAngus; Empresa, Usuario: Integer);
//e-mail ao responsavel da empresa (EMP_RESPONSAVEL) com o pedido de acesso do usuario novo. Sem responsavel com e-mail, avisa a
//Runtime, como antes. Erro no envio so vai para o log (o pedido ja foi gravado).
var
  Para, NomeEmpresa, NomeResponsavel, NomeUsuario, EmailUsuario: String;
begin
  try
    DM.Query1.Close;
    DM.Query1.SQL.Text:='select EMP_NOME, USU_NOME, USU_EMAIL from EMPRESAS left join USUARIOS on EMP_RESPONSAVEL=USU_CODIGO '+
                        'where EMP_CODIGO=:empresa';
    DM.Query1.ParamByName('empresa').AsInteger:=Empresa;
    DM.Query1.Open;
    NomeEmpresa:=DM.Query1.FieldByName('EMP_NOME').AsString;
    NomeResponsavel:=DM.Query1.FieldByName('USU_NOME').AsString;
    Para:=Trim(DM.Query1.FieldByName('USU_EMAIL').AsString);
    DM.Query1.Close;

    DM.Query1.SQL.Text:='select USU_NOME, USU_EMAIL from USUARIOS where USU_CODIGO=:usuario';
    DM.Query1.ParamByName('usuario').AsInteger:=Usuario;
    DM.Query1.Open;
    NomeUsuario:=DM.Query1.FieldByName('USU_NOME').AsString;
    EmailUsuario:=DM.Query1.FieldByName('USU_EMAIL').AsString;
    DM.Query1.Close;

    if Para='' then
    begin
      FormMain.Logar(PrefixLog+'(inserir) empresa '+Empresa.ToString+' sem responsavel com e-mail: aviso para a Runtime.');
      Para:='rogerio@pett.com.br';
      NomeResponsavel:='Runtime';
    end;

    EnviarEmailAngus(DM,Para,'','Pedido de acesso à empresa '+NomeEmpresa,
      'Olá, '+NomeResponsavel+'.<br/><br/>'+
      'O usuário <b>'+NomeUsuario+'</b> ('+EmailUsuario+') pediu acesso à empresa <b>'+NomeEmpresa+'</b> no Angus.<br/><br/>'+
      'O acesso dele fica pendente até ser liberado. Se você não conhece este usuário, não libere o acesso.<br/><br/>'+
      'Para liberar ou recusar, entre em contato com a Runtime Sistemas.<br/><br/>');
  except on ex:Exception do
    FormMain.Logar(PrefixLog+'(inserir) e-mail ao responsavel: '+ex.Message);
  end;
end;

end.
