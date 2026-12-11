//Atualizacoes:
//2026.11.28 - op=relatorio: relatorio IpiFast (copiado do Firenet), todos os registros, em PDF base64.
//2026.11.29 - Controle de acessos: funcoes registradas no RegistrarRotas (RegistrarFuncao); listar e localizar ficam livres.
//2026.11.30 - Libera o objeto do GetUserFromToken no fim das funcoes que o usam (vazava memoria a cada chamada).
unit Firenet.Ipi;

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
  PrefixLog='FIRENET.IPI: ';
  Campos='IPI_CODIGO, IPI_DESCRICAO, IPI_DTATUALIZACAO, IPI_DTCADASTRO, IPI_USUARIO';

implementation
uses Acessos, Funcoes, IpiFast;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/ipi', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar, localizar e as leituras usadas por outras telas.
  RegistrarFuncao('firenet/ipi','visualizar','IPI','Visualizar');
  RegistrarFuncao('firenet/ipi','atualizar', 'IPI','Editar');
  RegistrarFuncao('firenet/ipi','inserir',   'IPI','Incluir');
  RegistrarFuncao('firenet/ipi','excluir',   'IPI','Excluir');
  RegistrarFuncao('firenet/ipi','relatorio', 'IPI','Imprimir');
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
  Pagina, Registros, Skip, IPI_CODIGO: Integer;
  Where, IPI_DESCRICAO: String;
  Listagem: TJSONArray;
  Retorno: TJSONObject;
begin
  try
    Pagina       :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    IPI_CODIGO   :=SoNumeros(Req.ContentFields.Field('IPI_CODIGO').AsString);
    IPI_DESCRICAO:=San(Req.ContentFields.Field('IPI_DESCRICAO').AsString);
    Where:='';
    if IPI_CODIGO<>0     then Where:=Where+' and IPI_CODIGO='+IPI_CODIGO.ToString;
    if IPI_DESCRICAO<>'' then Where:=Where+' and IPI_DESCRICAO like '+QuotedStr(IPI_DESCRICAO+'%');

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+IPI_CODIGO.ToString+', DESCRICAO: '+IPI_DESCRICAO);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from IPI where 1=1 '+Where+' order by IPI_DESCRICAO');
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
  IPI_CODIGO: Integer;
begin
  try
    IPI_CODIGO:=SoNumeros(Req.ContentFields.Field('IPI_CODIGO').AsString);

    FormMain.Logar(PrefixLog+'(visualizar) '+IPI_CODIGO.ToString);

    DM.TBIpi.Close;
    DM.TBIpi.ParamByName('codigo').AsInteger:=IPI_CODIGO;
    DM.TBIpi.Open;
    if DM.TBIpi.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    Registro:=DM.TBIpi.ToJSONObject;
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
  IPI_CODIGO: Integer;
  IPI_DESCRICAO: String;
begin
  Usuario:=nil;
  try
    IPI_CODIGO:=SoNumeros(Req.ContentFields.Field('IPI_CODIGO').AsString);
    IPI_DESCRICAO:=San(Req.ContentFields.Field('IPI_DESCRICAO').AsString);

    Obrigatorio(IPI_DESCRICAO,'Descrição');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(atualizar) '+IPI_CODIGO.ToString);

    DM.TBIpi.Close;
    DM.TBIpi.ParamByName('codigo').AsInteger:=IPI_CODIGO;
    DM.TBIpi.Open;
    if DM.TBIpi.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBIpi.Edit;
    DM.TBIpiIPI_DESCRICAO.Value:=IPI_DESCRICAO;
    DM.TBIpiIPI_DTATUALIZACAO.Value:=Date;
    DM.TBIpiIPI_HRATUALIZACAO.Value:=Time;
    DM.TBIpiIPI_USUARIO.Value:=Usuario.GetValue<String>('USU_APELIDO');
    DM.TBIpi.Post;

    Registro:=DM.TBIpi.ToJSONObject;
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
  IPI_CODIGO: Integer;
  IPI_DESCRICAO: String;
begin
  Usuario:=nil;
  try
    IPI_CODIGO:=SoNumeros(Req.ContentFields.Field('IPI_CODIGO').AsString);
    IPI_DESCRICAO:=San(Req.ContentFields.Field('IPI_DESCRICAO').AsString);

    Obrigatorio(IPI_CODIGO.ToString,'Código','0');
    Obrigatorio(IPI_DESCRICAO,'Descrição');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(inserir) ');

    DM.TBIpi.Open;
    DM.TBIpi.Insert;
    DM.TBIpiIPI_CODIGO.Value:=IPI_CODIGO;
    DM.TBIpiIPI_DESCRICAO.Value:=IPI_DESCRICAO;
    DM.TBIpiIPI_DTATUALIZACAO.Value:=Date;
    DM.TBIpiIPI_DTCADASTRO.Value:=Date;
    DM.TBIpiIPI_HRATUALIZACAO.Value:=Time;
    DM.TBIpiIPI_HRCADASTRO.Value:=Time;
    DM.TBIpiIPI_USUARIO.Value:=Usuario.GetValue<String>('USU_APELIDO');
    DM.TBIpi.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBIpi.ToJSONObject);

    DM.TBIpi.Close;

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
  IPI_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    IPI_CODIGO:=SoNumeros(Req.ContentFields.Field('IPI_CODIGO').AsString);
    if IPI_CODIGO=0 then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(excluir) '+IPI_CODIGO.ToString);

    DM.TBIpi.Close;
    DM.TBIpi.ParamByName('codigo').AsInteger:=IPI_CODIGO;
    DM.TBIpi.Open;
    if DM.TBIpi.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBIpi.Delete;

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
  Retorno: TJSONObject;
  IPI_CODIGO: Integer;
begin
  try
    IPI_CODIGO:=Req.ContentFields.Field('IPI_CODIGO').AsInteger;
    if IPI_CODIGO.ToString='0' then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(localizar) '+IPI_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select IPI_CODIGO, IPI_DESCRICAO from IPI where IPI_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=IPI_CODIGO;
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
  FormIpiFast: TFormIpiFast;
begin
  Result:=nil;
  Retorno:=nil;
  Usuario:=nil;
  FormIpiFast:=nil;
  try
    FormMain.Logar(PrefixLog+'(relatorio)');

    Usuario:=GetUserFromToken(Req);

    DM.TBEmpresa.Close;
    DM.TBEmpresa.ParamByName('codigo').AsInteger:=1;
    DM.TBEmpresa.Open;

    FormIpiFast:=TFormIpiFast.Create(nil);
    try
      //conexao da requisicao (a do .dfm aponta para o DM de projeto, que pode ser de outra empresa).
      FormIpiFast.TR01.Connection:=DM.FDConnection1;
      FormIpiFast.QY01.Connection:=DM.FDConnection1;
      FormIpiFast.QY01.Close;
      FormIpiFast.QY01.Open;
      FormIpiFast.frxReport1.Variables['TITULO'] :=QuotedStr('IPI');
      CarregarLogoSVGFast(DM,FormIpiFast.frxReport1);
      FormIpiFast.frxReport1.Variables['USUARIO']:=QuotedStr(Usuario.GetValue<String>('USU_APELIDO'));
      FormIpiFast.frxReport1.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
      FormIpiFast.frxReport1.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
      FormIpiFast.frxReport1.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);

      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','N');
      Retorno.AddPair('msg',ExportarRelatorioBase64(FormIpiFast.frxReport1,FormIpiFast.frxPDFExport1));
      Result:=Retorno;
    finally
      FreeAndNil(FormIpiFast);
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