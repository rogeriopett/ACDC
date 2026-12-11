//Atualizacoes:
//2026.11.28 - op=relatorio: relatorio MotivosFast (copiado do Firenet), todos os registros, em PDF base64.
//2026.11.29 - Controle de acessos: funcoes registradas no RegistrarRotas (RegistrarFuncao); listar e localizar ficam livres.
//2026.11.30 - Libera o objeto do GetUserFromToken no fim das funcoes que o usam (vazava memoria a cada chamada).
unit Firenet.Motivos;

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
  PrefixLog='FIRENET.MOTIVOS: ';
  Campos='MOT_CODIGO, MOT_DESCRICAO, MOT_DTATUALIZACAO, MOT_DTCADASTRO, MOT_STATUS, MOT_USUARIO';

implementation
uses Acessos, Funcoes, MotivosFast;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/motivos', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar, localizar e as leituras usadas por outras telas.
  RegistrarFuncao('firenet/motivos','visualizar','Motivos','Visualizar');
  RegistrarFuncao('firenet/motivos','atualizar', 'Motivos','Editar');
  RegistrarFuncao('firenet/motivos','inserir',   'Motivos','Incluir');
  RegistrarFuncao('firenet/motivos','excluir',   'Motivos','Excluir');
  RegistrarFuncao('firenet/motivos','relatorio', 'Motivos','Imprimir');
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
  Pagina, Registros, Skip, MOT_CODIGO: Integer;
  Where, MOT_DESCRICAO: String;
  Listagem: TJSONArray;
  Retorno: TJSONObject;
begin
  try
    Pagina       :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    MOT_CODIGO   :=SoNumeros(Req.ContentFields.Field('MOT_CODIGO').AsString);
    MOT_DESCRICAO:=San(Req.ContentFields.Field('MOT_DESCRICAO').AsString);
    Where:='';
    if MOT_CODIGO<>0     then Where:=Where+' and MOT_CODIGO='+MOT_CODIGO.ToString;
    if MOT_DESCRICAO<>'' then Where:=Where+' and MOT_DESCRICAO like '+QuotedStr(MOT_DESCRICAO+'%');

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+MOT_CODIGO.ToString+', DESCRICAO: '+MOT_DESCRICAO);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from MOTIVOS where 1=1 '+Where+' order by MOT_DESCRICAO');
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
  MOT_CODIGO: Integer;
begin
  try
    MOT_CODIGO:=SoNumeros(Req.ContentFields.Field('MOT_CODIGO').AsString);

    FormMain.Logar(PrefixLog+'(visualizar) '+MOT_CODIGO.ToString);

    DM.TBMotivos.Close;
    DM.TBMotivos.ParamByName('codigo').AsInteger:=MOT_CODIGO;
    DM.TBMotivos.Open;
    if DM.TBMotivos.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    Registro:=DM.TBMotivos.ToJSONObject;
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
  MOT_CODIGO: Integer;
  MOT_DESCRICAO, MOT_STATUS: String;
begin
  Usuario:=nil;
  try
    MOT_CODIGO:=SoNumeros(Req.ContentFields.Field('MOT_CODIGO').AsString);
    MOT_DESCRICAO:=San(Req.ContentFields.Field('MOT_DESCRICAO').AsString);
    MOT_STATUS:=San(Req.ContentFields.Field('MOT_STATUS').AsString);

    Obrigatorio(MOT_DESCRICAO,'Descrição');
    Obrigatorio(MOT_STATUS,'Status');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(atualizar) '+MOT_CODIGO.ToString);

    DM.TBMotivos.Close;
    DM.TBMotivos.ParamByName('codigo').AsInteger:=MOT_CODIGO;
    DM.TBMotivos.Open;
    if DM.TBMotivos.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBMotivos.Edit;
    DM.TBMotivosMOT_DESCRICAO.Value:=MOT_DESCRICAO;
    DM.TBMotivosMOT_DTATUALIZACAO.Value:=Date;
    DM.TBMotivosMOT_HRATUALIZACAO.Value:=Time;
    DM.TBMotivosMOT_STATUS.Value:=MOT_STATUS;
    DM.TBMotivosMOT_USUARIO.Value:=Usuario.GetValue<String>('USU_APELIDO');
    DM.TBMotivos.Post;

    Registro:=DM.TBMotivos.ToJSONObject;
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
  Retorno, Usuario: TJSONObject;
  MOT_DESCRICAO, MOT_STATUS: String;
begin
  Usuario:=nil;
  try
    MOT_DESCRICAO:=San(Req.ContentFields.Field('MOT_DESCRICAO').AsString);
    MOT_STATUS:=San(Req.ContentFields.Field('MOT_STATUS').AsString);

    Obrigatorio(MOT_DESCRICAO,'Descrição');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(inserir) ');

    DM.TBMotivos.Open;
    DM.TBMotivos.Insert;
    DM.TBMotivosMOT_DESCRICAO.Value:=MOT_DESCRICAO;
    DM.TBMotivosMOT_DTATUALIZACAO.Value:=Date;
    DM.TBMotivosMOT_DTCADASTRO.Value:=Date;
    DM.TBMotivosMOT_HRATUALIZACAO.Value:=Time;
    DM.TBMotivosMOT_HRCADASTRO.Value:=Time;
    DM.TBMotivosMOT_STATUS.Value:=MOT_STATUS;
    DM.TBMotivosMOT_USUARIO.Value:=Usuario.GetValue<String>('USU_APELIDO');
    DM.TBMotivos.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBMotivos.ToJSONObject);

    DM.TBMotivos.Close;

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
  MOT_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    MOT_CODIGO:=SoNumeros(Req.ContentFields.Field('MOT_CODIGO').AsString);
    if MOT_CODIGO=0 then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(excluir) '+MOT_CODIGO.ToString);

    DM.TBMotivos.Close;
    DM.TBMotivos.ParamByName('codigo').AsInteger:=MOT_CODIGO;
    DM.TBMotivos.Open;
    if DM.TBMotivos.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBMotivos.Delete;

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
  MOT_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    MOT_CODIGO:=Req.ContentFields.Field('MOT_CODIGO').AsInteger;
    if MOT_CODIGO.ToString='0' then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(localizar) '+MOT_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select MOT_CODIGO, MOT_DESCRICAO from MOTIVOS where MOT_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=MOT_CODIGO;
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
  FormMotivosFast: TFormMotivosFast;
begin
  Result:=nil;
  Retorno:=nil;
  Usuario:=nil;
  FormMotivosFast:=nil;
  try
    FormMain.Logar(PrefixLog+'(relatorio)');

    Usuario:=GetUserFromToken(Req);

    DM.TBEmpresa.Close;
    DM.TBEmpresa.ParamByName('codigo').AsInteger:=1;
    DM.TBEmpresa.Open;

    FormMotivosFast:=TFormMotivosFast.Create(nil);
    try
      //conexao da requisicao (a do .dfm aponta para o DM de projeto, que pode ser de outra empresa).
      FormMotivosFast.TR01.Connection:=DM.FDConnection1;
      FormMotivosFast.QY01.Connection:=DM.FDConnection1;
      FormMotivosFast.QY01.Close;
      FormMotivosFast.QY01.Open;
      FormMotivosFast.frxReport1.Variables['TITULO'] :=QuotedStr('Motivos');
      CarregarLogoSVGFast(DM,FormMotivosFast.frxReport1);
      FormMotivosFast.frxReport1.Variables['USUARIO']:=QuotedStr(Usuario.GetValue<String>('USU_APELIDO'));
      FormMotivosFast.frxReport1.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
      FormMotivosFast.frxReport1.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
      FormMotivosFast.frxReport1.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);

      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','N');
      Retorno.AddPair('msg',ExportarRelatorioBase64(FormMotivosFast.frxReport1,FormMotivosFast.frxPDFExport1));
      Result:=Retorno;
    finally
      FreeAndNil(FormMotivosFast);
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