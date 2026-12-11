//Atualizacoes:
//2026.11.28 - op=relatorio: relatorio de convenios (ConveniosFast copiado do Firenet), todos os registros, em PDF base64.
//2026.11.29 - Controle de acessos: funcoes registradas no RegistrarRotas (RegistrarFuncao); listar e localizar ficam livres.
//2026.11.30 - Libera o objeto do GetUserFromToken no fim das funcoes que o usam (vazava memoria a cada chamada).
//2026.12.10 - Rota do modulo Clinica (RegistrarModulo): bloqueada nas empresas sem o modulo habilitado.
unit Firenet.Convenios;

interface

uses Horse, System.JSON, System.SysUtils, DataSet.Serialize, Main, DataModFirenet;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Localizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Relatorio(DM: TDMFirenet; Req: THorseRequest): TJSONObject;

const
  PrefixLog='FIRENET.CONVENIOS: ';
  Campos='COV_CODIGO, COV_DESCRICAO, COV_DTATUALIZACAO, COV_DTCADASTRO, COV_STATUS, COV_USUARIO';

implementation
uses Acessos, Funcoes, ConveniosFast;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/convenios', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar, localizar e as leituras usadas por outras telas.
  RegistrarFuncao('firenet/convenios','visualizar','Convênios','Visualizar');
  RegistrarFuncao('firenet/convenios','atualizar', 'Convênios','Editar');
  RegistrarFuncao('firenet/convenios','inserir',   'Convênios','Incluir');
  RegistrarFuncao('firenet/convenios','excluir',   'Convênios','Excluir');
  RegistrarFuncao('firenet/convenios','relatorio', 'Convênios','Imprimir');
  RegistrarModulo('firenet/convenios',MODULO_CLINICA); //modulo Clinica: a empresa precisa ter o modulo habilitado.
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
      if Operacao='localizar'  then Res.Send( Localizar(DM,Req)  ).Status(200) else
      if Operacao='relatorio'  then Res.Send( Relatorio(DM,Req)  ).Status(200) else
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
  Pagina, Registros, Skip, COV_CODIGO: Integer;
  Where, COV_DESCRICAO: String;
  Listagem: TJSONArray;
  Retorno: TJSONObject;
begin
  try
    Pagina       :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    COV_CODIGO   :=SoNumeros(Req.ContentFields.Field('COV_CODIGO').AsString);
    COV_DESCRICAO:=San(Req.ContentFields.Field('COV_DESCRICAO').AsString);
    Where:='';
    if COV_CODIGO<>0     then Where:=Where+' and COV_CODIGO='+COV_CODIGO.ToString;
    if COV_DESCRICAO<>'' then Where:=Where+' and COV_DESCRICAO like '+QuotedStr(COV_DESCRICAO+'%');

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+COV_CODIGO.ToString+', DESCRICAO: '+COV_DESCRICAO);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from CONVENIOS where 1=1 '+Where+' order by COV_DESCRICAO');
    DM.Query1.Open;
    DM.Query1.FetchAll;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('rpp',FormMain.Edit2.Text);
    Retorno.AddPair('contador',DM.Query1.RecordCount);
    Retorno.AddPair('msg',DM.Query1.ToJSONArray);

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

function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Registro: TJSONObject;
  COV_CODIGO: Integer;
begin
  try
    COV_CODIGO:=SoNumeros(Req.ContentFields.Field('COV_CODIGO').AsString);

    FormMain.Logar(PrefixLog+'(visualizar) '+COV_CODIGO.ToString);

    DM.TBConvenios.Close;
    DM.TBConvenios.ParamByName('codigo').AsInteger:=COV_CODIGO;
    DM.TBConvenios.Open;
    if DM.TBConvenios.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    Registro:=DM.TBConvenios.ToJSONObject;
    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Registro);
    DM.Query1.Close;

    Result:=Retorno;

  except on ex:Exception do
    begin
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Registro, Usuario: TJSONObject;
  Listagem: TJSONArray;
  COV_CODIGO: Integer;
  COV_DESCRICAO: String;
begin
  Usuario:=nil;
  try
    COV_CODIGO:=SoNumeros(Req.ContentFields.Field('COV_CODIGO').AsString);
    COV_DESCRICAO:=San(Req.ContentFields.Field('COV_DESCRICAO').AsString);

    Obrigatorio(COV_DESCRICAO,'Descrição');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(atualizar) '+COV_CODIGO.ToString);

    DM.TBConvenios.Close;
    DM.TBConvenios.ParamByName('codigo').AsInteger:=COV_CODIGO;
    DM.TBConvenios.Open;
    if DM.TBConvenios.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBConvenios.Edit;
    DM.TBConveniosCOV_DESCRICAO.Value:=COV_DESCRICAO;
    DM.TBConveniosCOV_DTATUALIZACAO.Value:=Date;
    DM.TBConveniosCOV_HRATUALIZACAO.Value:=Time;
    DM.TBConveniosCOV_OBSERVACOES.Value:=San(Req.ContentFields.Field('COV_OBSERVACOES').AsString,0);
    DM.TBConveniosCOV_STATUS.Value:=San(Req.ContentFields.Field('COV_STATUS').AsString);
    DM.TBConveniosCOV_USUARIO.Value:=Usuario.GetValue<String>('USU_APELIDO');
    DM.TBConvenios.Post;

    Registro:=DM.TBConvenios.ToJSONObject;
    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Registro);

    Result:=Retorno;

  except on ex:Exception do
    begin
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  COV_DESCRICAO: String;
  Retorno, Usuario: TJSONObject;
begin
  Usuario:=nil;
  try
    COV_DESCRICAO:=San(Req.ContentFields.Field('COV_DESCRICAO').AsString);

    Obrigatorio(COV_DESCRICAO,'Descrição');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(inserir) ');

    DM.TBConvenios.Open;
    DM.TBConvenios.Insert;
    DM.TBConveniosCOV_DESCRICAO.Value:=COV_DESCRICAO;
    DM.TBConveniosCOV_DTATUALIZACAO.Value:=Date;
    DM.TBConveniosCOV_DTCADASTRO.Value:=Date;
    DM.TBConveniosCOV_HRATUALIZACAO.Value:=Time;
    DM.TBConveniosCOV_HRCADASTRO.Value:=Time;
    DM.TBConveniosCOV_OBSERVACOES.Value:=San(Req.ContentFields.Field('COV_OBSERVACOES').AsString,0);
    DM.TBConveniosCOV_STATUS.Value:=San(Req.ContentFields.Field('COV_STATUS').AsString);
    DM.TBConveniosCOV_USUARIO.Value:=Usuario.GetValue<String>('USU_APELIDO');
    DM.TBConvenios.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBConvenios.ToJSONObject);

    DM.TBConvenios.Close;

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
  FreeAndNil(Usuario); //o GetUserFromToken cria um objeto novo a cada chamada.
end;

function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  COV_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    COV_CODIGO:=SoNumeros(Req.ContentFields.Field('COV_CODIGO').AsString);
    if COV_CODIGO=0 then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(excluir) '+COV_CODIGO.ToString);

    DM.TBConvenios.Close;
    DM.TBConvenios.ParamByName('codigo').AsInteger:=COV_CODIGO;
    DM.TBConvenios.Open;
    if DM.TBConvenios.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBConvenios.Delete;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg','Registro eliminado com sucesso.');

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

function Localizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  COV_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    COV_CODIGO:=Req.ContentFields.Field('COV_CODIGO').AsInteger;
    if COV_CODIGO.ToString='0' then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(localizar) '+COV_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select COV_CODIGO, COV_DESCRICAO from CONVENIOS where COV_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=COV_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Registro não localizado.');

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

//###### RELATORIOS #######
function Relatorio(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var Retorno, Usuario: TJSONObject;
  FormConveniosFast: TFormConveniosFast;
begin
  Result:=nil;
  Retorno:=nil;
  Usuario:=nil;
  FormConveniosFast:=nil;
  try
    FormMain.Logar(PrefixLog+'(relatorio)');

    Usuario:=GetUserFromToken(Req);

    DM.TBEmpresa.Close;
    DM.TBEmpresa.ParamByName('codigo').AsInteger:=1;
    DM.TBEmpresa.Open;

    FormConveniosFast:=TFormConveniosFast.Create(nil);
    try
      //conexao da requisicao (a do .dfm aponta para o DM de projeto, que pode ser de outra empresa).
      FormConveniosFast.TR01.Connection:=DM.FDConnection1;
      FormConveniosFast.QY01.Connection:=DM.FDConnection1;
      FormConveniosFast.QY01.Close;
      FormConveniosFast.QY01.Open;
      FormConveniosFast.frxReport1.Variables['TITULO'] :=QuotedStr('Convênios');
      CarregarLogoSVGFast(DM,FormConveniosFast.frxReport1);
      FormConveniosFast.frxReport1.Variables['USUARIO']:=QuotedStr(Usuario.GetValue<String>('USU_APELIDO'));
      FormConveniosFast.frxReport1.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
      FormConveniosFast.frxReport1.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
      FormConveniosFast.frxReport1.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);

      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','N');
      Retorno.AddPair('msg',ExportarRelatorioBase64(FormConveniosFast.frxReport1,FormConveniosFast.frxPDFExport1));
      Result:=Retorno;
    finally
      FreeAndNil(FormConveniosFast);
      if Assigned(Usuario) then FreeAndNil(Usuario);
    end;

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(relatorio) exception: '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

end.