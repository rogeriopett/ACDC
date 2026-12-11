//Atualizacoes:
//2026.12.03 - Criada: respostas prontas do atendimento pelo WhatsApp (tabela ZAPRESPOSTAS), disponiveis para todos os usuarios.
//             CRUD + op respostas (livre: as ativas com o texto e os valores das variaveis {vendedor} e {empresa}).
unit Firenet.ZapRespostas;

//##############################################################################
// ZAR_ATALHO: ate 15 caracteres, so letras minusculas, numeros, _ e -, sem a  //
// barra (no Angus, a vendedora digita /atalho no campo da mensagem). Unico:  //
// conferido aqui, porque a tabela nao tem indice unico.                      //
// ZAR_TEXTO: blob binario com o texto em UTF-8, como o ZAM_TEXTO (emojis).   //
// Variaveis no texto, trocadas pelo Angus ao inserir: {saudacao}, {nome},    //
// {primeiro_nome}, {vendedor} e {empresa}.                                   //
//##############################################################################

interface

uses Horse, System.JSON, System.SysUtils, DataSet.Serialize, Main, DataModFirenet;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Respostas(DM: TDMFirenet; Req: THorseRequest): TJSONObject;

const
  PrefixLog='FIRENET.ZAPRESPOSTAS: ';
  Campos='ZAR_CODIGO, ZAR_ATALHO, ZAR_TITULO, ZAR_STATUS, ZAR_DTATUALIZACAO, ZAR_USUARIO';

implementation
uses Acessos, Funcoes, FuncoesFirenet, WhatsAppConversas;

function RespostaJSON(DM: TDMFirenet; Codigo: Integer): TJSONObject; forward;
procedure LerCampos(DM: TDMFirenet; Req: THorseRequest; Codigo: Integer; out Atalho, Titulo, Status, Texto: String); forward;
function TextoDoBlob(DM: TDMFirenet; const Campo: String): String; forward;
function RetornoOK(Msg: TJSONValue): TJSONObject; forward;
function RetornoErro(const Msg: String): TJSONObject; forward;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/zaprespostas', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar e respostas (o atendimento usa o respostas).
  RegistrarFuncao('firenet/zaprespostas','visualizar','Respostas Prontas WhatsApp','Visualizar');
  RegistrarFuncao('firenet/zaprespostas','atualizar', 'Respostas Prontas WhatsApp','Editar');
  RegistrarFuncao('firenet/zaprespostas','inserir',   'Respostas Prontas WhatsApp','Incluir');
  RegistrarFuncao('firenet/zaprespostas','excluir',   'Respostas Prontas WhatsApp','Excluir');
  FormMain.Logar(PrefixLog+'Registrou rotas.');
end;

procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  DM: TDMFirenet;
  Retorno: TJSONObject;
  Operacao, Empresa: String;
begin
  try
    try
      DM:=TDMFirenet.Create(nil);

      Operacao:=San(Req.ContentFields.Field('op').AsString);
      Empresa:=San(Req.ContentFields.Field('empresa').AsString);
      if Empresa='' then
      begin
        FormMain.Logar(PrefixLog+'sem empresa.');
        raise Exception.Create('Empresa não informada.');
      end;

      DM.SetarBancoEmpresa(Empresa);

      if Operacao='listar'     then Res.Send( Listar(DM,Req)     ).Status(200) else
      if Operacao='visualizar' then Res.Send( Visualizar(DM,Req) ).Status(200) else
      if Operacao='atualizar'  then Res.Send( Atualizar(DM,Req)  ).Status(200) else
      if Operacao='inserir'    then Res.Send( Inserir(DM,Req)    ).Status(200) else
      if Operacao='excluir'    then Res.Send( Excluir(DM,Req)    ).Status(200) else
      if Operacao='respostas'  then Res.Send( Respostas(DM,Req)  ).Status(200) else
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

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Pagina, Registros, Skip, ZAR_CODIGO: Integer;
  ZAR_ATALHO, ZAR_TITULO, ZAR_STATUS: String;
  Retorno: TJSONObject;
begin
  try
    Pagina    :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    if Pagina<1 then Pagina:=1;
    ZAR_CODIGO:=SoNumeros(Req.ContentFields.Field('ZAR_CODIGO').AsString);
    ZAR_ATALHO:=LowerCase(San(Req.ContentFields.Field('ZAR_ATALHO').AsString,3)).Replace('/','');
    ZAR_TITULO:=San(Req.ContentFields.Field('ZAR_TITULO').AsString);
    ZAR_STATUS:=San(Req.ContentFields.Field('ZAR_STATUS').AsString,3);

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+ZAR_CODIGO.ToString+', ATALHO: '+ZAR_ATALHO+', TITULO: '+ZAR_TITULO);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from ZAPRESPOSTAS where 1=1');
    if ZAR_CODIGO<>0  then DM.Query1.SQL.Add(' and ZAR_CODIGO=:codigo');
    if ZAR_ATALHO<>'' then DM.Query1.SQL.Add(' and ZAR_ATALHO starting with :atalho');
    if ZAR_TITULO<>'' then DM.Query1.SQL.Add(' and upper(ZAR_TITULO) containing upper(:titulo)');
    if ZAR_STATUS<>'' then DM.Query1.SQL.Add(' and ZAR_STATUS=:status');
    DM.Query1.SQL.Add(' order by ZAR_ATALHO');
    if ZAR_CODIGO<>0  then DM.Query1.ParamByName('codigo').AsInteger:=ZAR_CODIGO;
    if ZAR_ATALHO<>'' then DM.Query1.ParamByName('atalho').AsString:=ZAR_ATALHO;
    if ZAR_TITULO<>'' then DM.Query1.ParamByName('titulo').AsString:=ZAR_TITULO;
    if ZAR_STATUS<>'' then DM.Query1.ParamByName('status').AsString:=Copy(ZAR_STATUS,1,1);
    DM.Query1.Open;
    DM.Query1.FetchAll;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('rpp',FormMain.Edit2.Text);
    Retorno.AddPair('contador',DM.Query1.RecordCount);
    Retorno.AddPair('msg',DM.Query1.ToJSONArray);
    Result:=Retorno;

  except on ex:exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var ZAR_CODIGO: Integer;
begin
  try
    ZAR_CODIGO:=SoNumeros(Req.ContentFields.Field('ZAR_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(visualizar) '+ZAR_CODIGO.ToString);
    Result:=RetornoOK(RespostaJSON(DM,ZAR_CODIGO));

  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Usuario: TJSONObject;
  ZAR_CODIGO: Integer;
  Atalho, Titulo, Status, Texto: String;
begin
  Usuario:=nil;
  try
    ZAR_CODIGO:=SoNumeros(Req.ContentFields.Field('ZAR_CODIGO').AsString);
    Obrigatorio(ZAR_CODIGO.ToString,'Código','0');
    LerCampos(DM,Req,ZAR_CODIGO,Atalho,Titulo,Status,Texto);
    FormMain.Logar(PrefixLog+'(atualizar) '+ZAR_CODIGO.ToString+' /'+Atalho);

    Usuario:=GetUserFromToken(Req);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('update ZAPRESPOSTAS set ZAR_ATALHO=:atalho, ZAR_TITULO=:titulo, ZAR_STATUS=:status, ZAR_TEXTO=:texto, '+
      'ZAR_DTATUALIZACAO=:data, ZAR_HRATUALIZACAO=:hora, ZAR_USUARIO=:usuario where ZAR_CODIGO=:codigo');
    DM.Query1.ParamByName('atalho').AsString:=Atalho;
    DM.Query1.ParamByName('titulo').AsString:=Titulo;
    DM.Query1.ParamByName('status').AsString:=Status;
    DM.Query1.ParamByName('texto').AsBlob:=UTF8Encode(Texto);
    DM.Query1.ParamByName('data').AsDate:=Date;
    DM.Query1.ParamByName('hora').AsTime:=Time;
    DM.Query1.ParamByName('usuario').AsString:=Copy(Usuario.GetValue<String>('USU_APELIDO'),1,20);
    DM.Query1.ParamByName('codigo').AsInteger:=ZAR_CODIGO;
    DM.Query1.ExecSQL;
    if DM.Query1.RowsAffected=0 then
    raise Exception.Create('Registro não encontrado.');

    Result:=RetornoOK(RespostaJSON(DM,ZAR_CODIGO));

  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Usuario: TJSONObject;
  ZAR_CODIGO: Integer;
  Atalho, Titulo, Status, Texto: String;
begin
  Usuario:=nil;
  try
    LerCampos(DM,Req,0,Atalho,Titulo,Status,Texto);
    FormMain.Logar(PrefixLog+'(inserir) /'+Atalho);

    Usuario:=GetUserFromToken(Req);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select gen_id(GEN_ZAPRESPOSTAS,1) as CODIGO from RDB$DATABASE');
    DM.Query1.Open;
    ZAR_CODIGO:=DM.Query1.FieldByName('CODIGO').AsInteger;
    DM.Query1.Close;

    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('insert into ZAPRESPOSTAS (ZAR_CODIGO, ZAR_ATALHO, ZAR_TITULO, ZAR_STATUS, ZAR_TEXTO, ZAR_DTCADASTRO, ZAR_HRCADASTRO, '+
      'ZAR_DTATUALIZACAO, ZAR_HRATUALIZACAO, ZAR_USUARIO) values (:codigo, :atalho, :titulo, :status, :texto, :data, :hora, :data, :hora, :usuario)');
    DM.Query1.ParamByName('codigo').AsInteger:=ZAR_CODIGO;
    DM.Query1.ParamByName('atalho').AsString:=Atalho;
    DM.Query1.ParamByName('titulo').AsString:=Titulo;
    DM.Query1.ParamByName('status').AsString:=Status;
    DM.Query1.ParamByName('texto').AsBlob:=UTF8Encode(Texto);
    DM.Query1.ParamByName('data').AsDate:=Date;
    DM.Query1.ParamByName('hora').AsTime:=Time;
    DM.Query1.ParamByName('usuario').AsString:=Copy(Usuario.GetValue<String>('USU_APELIDO'),1,20);
    DM.Query1.ExecSQL;

    Result:=RetornoOK(RespostaJSON(DM,ZAR_CODIGO));

  except on ex:exception do
    Result:=RetornoErro(ex.Message);
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var ZAR_CODIGO: Integer;
begin
  try
    ZAR_CODIGO:=SoNumeros(Req.ContentFields.Field('ZAR_CODIGO').AsString);
    if ZAR_CODIGO=0 then
    raise Exception.Create('Código não informado.');
    FormMain.Logar(PrefixLog+'(excluir) '+ZAR_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('delete from ZAPRESPOSTAS where ZAR_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=ZAR_CODIGO;
    DM.Query1.ExecSQL;
    if DM.Query1.RowsAffected=0 then
    raise Exception.Create('Registro não encontrado.');

    Result:=RetornoOK(TJSONString.Create('Registro eliminado com sucesso.'));

  except on ex:exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Respostas(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//as respostas ativas para o atendimento, com o texto, e os valores das variaveis que dependem do Phill:
//VENDEDOR = nome do vendedor do usuario (sem vendedor, o nome do usuario) e EMPRESA = nome fantasia (sem ele, a razao social).
var
  Usuario, Variaveis, Item: TJSONObject;
  Lista: TJSONArray;
  Vendedor: String;
begin
  Usuario:=nil;
  Result:=nil;
  try
    FormMain.Logar(PrefixLog+'(respostas)');

    Lista:=TJSONArray.Create;
    Variaveis:=TJSONObject.Create;
    Result:=TJSONObject.Create;
    Result.AddPair('erro','N');
    Result.AddPair('msg',Lista);
    Result.AddPair('VARIAVEIS',Variaveis);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select ZAR_CODIGO, ZAR_ATALHO, ZAR_TITULO, ZAR_TEXTO from ZAPRESPOSTAS where ZAR_STATUS=''A'' order by ZAR_ATALHO');
    DM.Query1.Open;
    while not DM.Query1.Eof do
    begin
      Item:=TJSONObject.Create;
      Item.AddPair('ZAR_CODIGO',TJSONNumber.Create(DM.Query1.FieldByName('ZAR_CODIGO').AsInteger));
      Item.AddPair('ZAR_ATALHO',DM.Query1.FieldByName('ZAR_ATALHO').AsString);
      Item.AddPair('ZAR_TITULO',DM.Query1.FieldByName('ZAR_TITULO').AsString);
      Item.AddPair('ZAR_TEXTO',TextoDoBlob(DM,'ZAR_TEXTO'));
      Lista.AddElement(Item);
      DM.Query1.Next;
    end;
    DM.Query1.Close;

    VendedorUsuario(DM,Req,Vendedor);
    if Vendedor='' then
    begin
      Usuario:=GetUserFromToken(Req);
      if Assigned(Usuario) then Vendedor:=Usuario.GetValue<String>('USU_NOME','');
    end;
    Variaveis.AddPair('VENDEDOR',Vendedor);

    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select coalesce(nullif(trim(EMP_NOMEFANTASIA),''''),EMP_NOME) as NOME from EMPRESA where EMP_CODIGO=1');
    DM.Query1.Open;
    Variaveis.AddPair('EMPRESA',DM.Query1.FieldByName('NOME').AsString);
    DM.Query1.Close;

  except on ex:exception do
    begin
      FreeAndNil(Result);
      Result:=RetornoErro(ex.Message);
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

//###### AUXILIARES #######

function TextoDoBlob(DM: TDMFirenet; const Campo: String): String;
//ZAR_TEXTO e binario com o texto em UTF-8.
begin
  if DM.Query1.FieldByName(Campo).IsNull then
  Result:='' else
  Result:=TEncoding.UTF8.GetString(DM.Query1.FieldByName(Campo).AsBytes);
end;

function RespostaJSON(DM: TDMFirenet; Codigo: Integer): TJSONObject;
begin
  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select ZAR_CODIGO, ZAR_ATALHO, ZAR_TITULO, ZAR_STATUS, ZAR_DTCADASTRO, ZAR_HRCADASTRO, '+
    'ZAR_DTATUALIZACAO, ZAR_HRATUALIZACAO, ZAR_USUARIO from ZAPRESPOSTAS where ZAR_CODIGO=:codigo');
  DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
  DM.Query1.Open;
  if DM.Query1.IsEmpty then
  raise Exception.Create('Registro não encontrado.');
  Result:=DM.Query1.ToJSONObject;
  DM.Query1.Close;

  //o blob vai a parte: o texto em UTF-8 decodificado.
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select ZAR_TEXTO from ZAPRESPOSTAS where ZAR_CODIGO=:codigo');
  DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
  DM.Query1.Open;
  Result.AddPair('ZAR_TEXTO',TextoDoBlob(DM,'ZAR_TEXTO'));
  DM.Query1.Close;
end;

procedure LerCampos(DM: TDMFirenet; Req: THorseRequest; Codigo: Integer; out Atalho, Titulo, Status, Texto: String);
//o texto vai como veio (com emojis e quebras de linha); o titulo vai para um varchar WIN1252.
var i: Integer;
begin
  Atalho:=Trim(LowerCase(Req.ContentFields.Field('ZAR_ATALHO').AsString));
  while Atalho.StartsWith('/') do Delete(Atalho,1,1);
  Titulo:=Trim(TextoWin1252(Req.ContentFields.Field('ZAR_TITULO').AsString,50));
  Status:=San(Req.ContentFields.Field('ZAR_STATUS').AsString,3);
  Texto :=Req.ContentFields.Field('ZAR_TEXTO').AsString;
  if Status='' then Status:='A';

  Obrigatorio(Atalho,'Atalho');
  if Length(Atalho)>15 then
  raise Exception.Create('O atalho pode ter até 15 caracteres.');
  for i:=1 to Length(Atalho) do
    if not CharInSet(Atalho[i],['a'..'z','0'..'9','_','-']) then
    raise Exception.Create('O atalho só pode ter letras sem acento, números, _ e -, sem espaços.');
  Obrigatorio(Titulo,'Título');
  if Trim(Texto)='' then
  raise Exception.Create('Informe o texto da resposta.');
  if (Status<>'A') and (Status<>'I') then
  raise Exception.Create('Status inválido (A=Ativo, I=Inativo).');

  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select ZAR_CODIGO from ZAPRESPOSTAS where ZAR_ATALHO=:atalho and ZAR_CODIGO<>:codigo');
  DM.Query1.ParamByName('atalho').AsString:=Atalho;
  DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
  DM.Query1.Open;
  if not DM.Query1.IsEmpty then
  raise Exception.Create('O atalho /'+Atalho+' já é usado na resposta '+DM.Query1.FieldByName('ZAR_CODIGO').AsString+'.');
  DM.Query1.Close;
end;

function RetornoOK(Msg: TJSONValue): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','N');
  Result.AddPair('msg',Msg);
end;

function RetornoErro(const Msg: String): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','S');
  Result.AddPair('token','valido');
  Result.AddPair('msg',Msg);
end;

end.
