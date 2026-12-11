//Atualizacoes:
//2026.11.28 - op=relatorio: relatorio VendedoresFast (copiado do Firenet), todos os registros, em PDF base64.
//2026.11.29 - Controle de acessos: funcoes registradas no RegistrarRotas (RegistrarFuncao); listar e localizar ficam livres.
//2026.11.30 - Libera o objeto do GetUserFromToken no fim das funcoes que o usam (vazava memoria a cada chamada).
//2026.12.02 - Saldo pelo vendedor do usuario na empresa (USUEMP.USE_VENDEDOR), no lugar do USE_FIRENET -> USUARIOS.USU_VENDEDOR; op usuario (livre): o vendedor do usuario logado.
unit Firenet.Vendedores;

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
function Combo(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Saldo(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function VendedorDoUsuarioLogado(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Relatorio(DM: TDMFirenet; Req: THorseRequest): TJSONObject;

const
  PrefixLog='FIRENET.VENDEDORES: ';
  Campos='VEN_CNPJ, VEN_CODIGO, VEN_COMISSAO, VEN_COMISSAOTIPO, VEN_COR, VEN_CPF, VEN_EMAIL, VEN_FONE1, VEN_FONE2, VEN_FONE3, VEN_NOME, VEN_SALARIOBASE, VEN_STATUS';

implementation
uses Acessos, Funcoes, FuncoesFirenet, VendedoresFast;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/vendedores', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar, localizar e as leituras usadas por outras telas (saldo e usuario).
  RegistrarFuncao('firenet/vendedores','visualizar','Vendedores','Visualizar');
  RegistrarFuncao('firenet/vendedores','atualizar', 'Vendedores','Editar');
  RegistrarFuncao('firenet/vendedores','inserir',   'Vendedores','Incluir');
  RegistrarFuncao('firenet/vendedores','excluir',   'Vendedores','Excluir');
  RegistrarFuncao('firenet/vendedores','relatorio', 'Vendedores','Imprimir');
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
      if Operacao='combo'      then Res.Send( Combo(DM,Req)      ).Status(200) else
      if Operacao='saldo'      then Res.Send( Saldo(DM,Req)      ).Status(200) else
      if Operacao='usuario'    then Res.Send( VendedorDoUsuarioLogado(DM,Req)      ).Status(200) else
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
  Pagina, Registros, Skip, VEN_CODIGO: Integer;
  Where, VEN_EMAIL, VEN_NOME: String;
  Listagem: TJSONArray;
  Retorno: TJSONObject;
begin
  try
    Pagina     :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    VEN_CODIGO :=SoNumeros(Req.ContentFields.Field('VEN_CODIGO').AsString);
    VEN_EMAIL  :=San(Req.ContentFields.Field('VEN_EMAIL').AsString);
    VEN_NOME   :=San(Req.ContentFields.Field('VEN_NOME').AsString);
    Where:='';
    if VEN_CODIGO<>0 then Where:=Where+' and VEN_CODIGO='+VEN_CODIGO.ToString;
    if VEN_EMAIL<>'' then Where:=Where+' and VEN_EMAIL like '+QuotedStr(VEN_EMAIL+'%');
    if VEN_NOME<>''  then Where:=Where+' and VEN_NOME like '+QuotedStr(VEN_NOME+'%');

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+VEN_CODIGO.ToString+', NOME: '+VEN_NOME);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from VENDEDORES where 1=1 '+Where+' order by VEN_NOME');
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
  VEN_CODIGO: Integer;
begin
  try
    VEN_CODIGO:=SoNumeros(Req.ContentFields.Field('VEN_CODIGO').AsString);

    FormMain.Logar(PrefixLog+'(visualizar) '+VEN_CODIGO.ToString);

    DM.TBVendedores.Close;
    DM.TBVendedores.ParamByName('codigo').AsInteger:=VEN_CODIGO;
    DM.TBVendedores.Open;
    if DM.TBVendedores.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    Registro:=DM.TBVendedores.ToJSONObject;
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
  VEN_NOME: String;
  VEN_CODIGO, VEN_EMAILCONTA: Integer;
begin
  Usuario:=nil;
  try
    VEN_CODIGO     :=SoNumeros(Req.ContentFields.Field('VEN_CODIGO').AsString);
    VEN_EMAILCONTA :=SoNumeros(Req.ContentFields.Field('VEN_EMAILCONTA').AsString);
    VEN_NOME       :=San(Req.ContentFields.Field('VEN_NOME').AsString);

    Obrigatorio(VEN_EMAILCONTA.ToString,'Conta de email','0');
    Obrigatorio(VEN_NOME,'Nome');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(atualizar) '+VEN_CODIGO.ToString);

    DM.TBVendedores.Close;
    DM.TBVendedores.ParamByName('codigo').AsInteger:=VEN_CODIGO;
    DM.TBVendedores.Open;
    if DM.TBVendedores.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBVendedores.Edit;
    DM.TBVendedoresVEN_ATUALIZAR.Value      :='S';
    DM.TBVendedoresVEN_BAIRRO.Value         :=San(Req.ContentFields.Field('VEN_BAIRRO').AsString);
    DM.TBVendedoresVEN_CEP.Value            :=FormatarCEP(Req.ContentFields.Field('VEN_CEP').AsString);
    DM.TBVendedoresVEN_CIDADE.Value         :=San(Req.ContentFields.Field('VEN_CIDADE').AsString);
    DM.TBVendedoresVEN_CIDADECODIGO.Value   :=SoNumeros(Req.ContentFields.Field('VEN_CIDADECODIGO').AsString);
    DM.TBVendedoresVEN_CNPJ.Value           :=FormatarCPFCNPJ(Req.ContentFields.Field('VEN_CNPJ').AsString);
    DM.TBVendedoresVEN_COMISSAO.Value       :=Req.ContentFields.Field('VEN_COMISSAO').AsExtended;
    DM.TBVendedoresVEN_COMISSAOTIPO.Value   :=San(Req.ContentFields.Field('VEN_COMISSAOTIPO').AsString);
    DM.TBVendedoresVEN_COMPLEMENTO.Value    :=San(Req.ContentFields.Field('VEN_COMPLEMENTO').AsString);
    DM.TBVendedoresVEN_CONTATO.Value        :=San(Req.ContentFields.Field('VEN_CONTATO').AsString);
    DM.TBVendedoresVEN_COR.Value            :=San(Req.ContentFields.Field('VEN_COR').AsString);
    DM.TBVendedoresVEN_CPF.Value            :=FormatarCPFCNPJ(Req.ContentFields.Field('VEN_CPF').AsString);
    DM.TBVendedoresVEN_DTATUALIZACAO.Value  :=Date;
    DM.TBVendedoresVEN_DTNASC.Clear;
    if Req.ContentFields.Field('VEN_DTNASC').AsString<>'' then
    DM.TBVendedoresVEN_DTNASC.Value         :=Req.ContentFields.Field('VEN_DTNASC').AsDate;
    DM.TBVendedoresVEN_EMAIL.Value          :=San(Req.ContentFields.Field('VEN_EMAIL').AsString);
    DM.TBVendedoresVEN_EMAILCONTA.Value     :=SoNumeros(Req.ContentFields.Field('VEN_EMAILCONTA').AsString);
    DM.TBVendedoresVEN_ENDERECO.Value       :=San(Req.ContentFields.Field('VEN_ENDERECO').AsString);
    DM.TBVendedoresVEN_ESTADO.Value         :=San(Req.ContentFields.Field('VEN_ESTADO').AsString);
    DM.TBVendedoresVEN_ESTADOCIVIL.Value    :=San(Req.ContentFields.Field('VEN_ESTADOCIVIL').AsString);
    DM.TBVendedoresVEN_FONE1.Value          :=FormatarFone(Req.ContentFields.Field('VEN_FONE1').AsString);
    DM.TBVendedoresVEN_FONE2.Value          :=FormatarFone(Req.ContentFields.Field('VEN_FONE2').AsString);
    DM.TBVendedoresVEN_FONE3.Value          :=FormatarFone(Req.ContentFields.Field('VEN_FONE3').AsString);
    DM.TBVendedoresVEN_HRATUALIZACAO.Value  :=Time;
    DM.TBVendedoresVEN_IE.Value             :=San(Req.ContentFields.Field('VEN_IE').AsString);
    DM.TBVendedoresVEN_MOSTRARAGENDA.Value  :=San(Req.ContentFields.Field('VEN_MOSTRARAGENDA').AsString);
    DM.TBVendedoresVEN_NOME.Value           :=VEN_NOME;
    DM.TBVendedoresVEN_NUMERO.Value         :=San(Req.ContentFields.Field('VEN_NUMERO').AsString);
    DM.TBVendedoresVEN_OBSERVACOES.Value    :=San(Req.ContentFields.Field('VEN_OBSERVACOES').AsString,0);
    DM.TBVendedoresVEN_REGPROFISSIONAL.Value:=San(Req.ContentFields.Field('VEN_REGPROFISSIONAL').AsString);
    DM.TBVendedoresVEN_RG.Value             :=San(Req.ContentFields.Field('VEN_RG').AsString);
    DM.TBVendedoresVEN_SALARIOBASE.Value    :=Req.ContentFields.Field('VEN_SALARIOBASE').AsExtended;
    //DM.TBVendedoresVEN_SALDOATUAL.Value   :=
    //DM.TBVendedoresVEN_SALDOHORAS.Value   :=
    DM.TBVendedoresVEN_SITE.Value           :=San(Req.ContentFields.Field('VEN_SITE').AsString,0);
    DM.TBVendedoresVEN_STATUS.Value         :=San(Req.ContentFields.Field('VEN_STATUS').AsString,2);
    DM.TBVendedoresVEN_TIPOPESSOA.Value     :=San(Req.ContentFields.Field('VEN_TIPOPESSOA').AsString);
    DM.TBVendedoresVEN_USUARIO.Value        :=Usuario.GetValue<String>('USU_APELIDO');
    DM.TBVendedores.Post;

    Registro:=DM.TBVendedores.ToJSONObject;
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
  VEN_NOME: String;
  VEN_EMAILCONTA: Integer;
begin
  Usuario:=nil;
  try
    VEN_EMAILCONTA :=SoNumeros(Req.ContentFields.Field('VEN_EMAILCONTA').AsString);
    VEN_NOME       :=San(Req.ContentFields.Field('VEN_NOME').AsString);

    Obrigatorio(VEN_EMAILCONTA.ToString,'Conta de email','0');
    Obrigatorio(VEN_NOME,'Nome');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(inserir) ');

    DM.TBVendedores.Open;
    DM.TBVendedores.Insert;
    DM.TBVendedoresVEN_ATUALIZAR.Value      :='S';
    DM.TBVendedoresVEN_BAIRRO.Value         :=San(Req.ContentFields.Field('VEN_BAIRRO').AsString);
    DM.TBVendedoresVEN_CEP.Value            :=FormatarCEP(Req.ContentFields.Field('VEN_CEP').AsString);
    DM.TBVendedoresVEN_CIDADE.Value         :=San(Req.ContentFields.Field('VEN_CIDADE').AsString);
    DM.TBVendedoresVEN_CIDADECODIGO.Value   :=SoNumeros(Req.ContentFields.Field('VEN_CIDADECODIGO').AsString);
    DM.TBVendedoresVEN_CNPJ.Value           :=FormatarCPFCNPJ(Req.ContentFields.Field('VEN_CNPJ').AsString);
    DM.TBVendedoresVEN_COMISSAO.Value       :=Req.ContentFields.Field('VEN_COMISSAO').AsExtended;
    DM.TBVendedoresVEN_COMISSAOTIPO.Value   :=San(Req.ContentFields.Field('VEN_COMISSAOTIPO').AsString);
    DM.TBVendedoresVEN_COMPLEMENTO.Value    :=San(Req.ContentFields.Field('VEN_COMPLEMENTO').AsString);
    DM.TBVendedoresVEN_CONTATO.Value        :=San(Req.ContentFields.Field('VEN_CONTATO').AsString);
    DM.TBVendedoresVEN_COR.Value            :=San(Req.ContentFields.Field('VEN_COR').AsString);
    DM.TBVendedoresVEN_CPF.Value            :=FormatarCPFCNPJ(Req.ContentFields.Field('VEN_CPF').AsString);
    DM.TBVendedoresVEN_DTATUALIZACAO.Value  :=Date;
    DM.TBVendedoresVEN_DTCADASTRO.Value     :=Date;
    DM.TBVendedoresVEN_DTNASC.Clear;
    if Req.ContentFields.Field('VEN_DTNASC').AsString<>'' then
    DM.TBVendedoresVEN_DTNASC.Value         :=Req.ContentFields.Field('VEN_DTNASC').AsDate;
    DM.TBVendedoresVEN_EMAIL.Value          :=San(Req.ContentFields.Field('VEN_EMAIL').AsString);
    DM.TBVendedoresVEN_EMAILCONTA.Value     :=SoNumeros(Req.ContentFields.Field('VEN_EMAILCONTA').AsString);
    DM.TBVendedoresVEN_ENDERECO.Value       :=San(Req.ContentFields.Field('VEN_ENDERECO').AsString);
    DM.TBVendedoresVEN_ESTADO.Value         :=San(Req.ContentFields.Field('VEN_ESTADO').AsString);
    DM.TBVendedoresVEN_ESTADOCIVIL.Value    :=San(Req.ContentFields.Field('VEN_ESTADOCIVIL').AsString);
    DM.TBVendedoresVEN_FONE1.Value          :=FormatarFone(Req.ContentFields.Field('VEN_FONE1').AsString);
    DM.TBVendedoresVEN_FONE2.Value          :=FormatarFone(Req.ContentFields.Field('VEN_FONE2').AsString);
    DM.TBVendedoresVEN_FONE3.Value          :=FormatarFone(Req.ContentFields.Field('VEN_FONE3').AsString);
    DM.TBVendedoresVEN_HRATUALIZACAO.Value  :=Time;
    DM.TBVendedoresVEN_HRCADASTRO.Value     :=Time;
    DM.TBVendedoresVEN_IE.Value             :=San(Req.ContentFields.Field('VEN_IE').AsString);
    DM.TBVendedoresVEN_MOSTRARAGENDA.Value  :=San(Req.ContentFields.Field('VEN_MOSTRARAGENDA').AsString);
    DM.TBVendedoresVEN_NOME.Value           :=VEN_NOME;
    DM.TBVendedoresVEN_NUMERO.Value         :=San(Req.ContentFields.Field('VEN_NUMERO').AsString);
    DM.TBVendedoresVEN_OBSERVACOES.Value    :=San(Req.ContentFields.Field('VEN_OBSERVACOES').AsString,0);
    DM.TBVendedoresVEN_REGPROFISSIONAL.Value:=San(Req.ContentFields.Field('VEN_REGPROFISSIONAL').AsString);
    DM.TBVendedoresVEN_RG.Value             :=San(Req.ContentFields.Field('VEN_RG').AsString);
    DM.TBVendedoresVEN_SALARIOBASE.Value    :=Req.ContentFields.Field('VEN_SALARIOBASE').AsExtended;
    DM.TBVendedoresVEN_SALDOATUAL.Value     :=0;
    DM.TBVendedoresVEN_SALDOHORAS.Value     :=0;
    DM.TBVendedoresVEN_SITE.Value           :=San(Req.ContentFields.Field('VEN_SITE').AsString,0);
    DM.TBVendedoresVEN_STATUS.Value         :=San(Req.ContentFields.Field('VEN_STATUS').AsString,2);
    DM.TBVendedoresVEN_TIPOPESSOA.Value     :=San(Req.ContentFields.Field('VEN_TIPOPESSOA').AsString);
    DM.TBVendedoresVEN_USUARIO.Value        :=Usuario.GetValue<String>('USU_APELIDO');

    DM.TBVendedores.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.TBVendedores.ToJSONObject);

    DM.TBVendedores.Close;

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
  VEN_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    VEN_CODIGO:=SoNumeros(Req.ContentFields.Field('VEN_CODIGO').AsString);
    if VEN_CODIGO=0 then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(excluir) '+VEN_CODIGO.ToString);

    DM.TBVendedores.Close;
    DM.TBVendedores.ParamByName('codigo').AsInteger:=VEN_CODIGO;
    DM.TBVendedores.Open;
    if DM.TBVendedores.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBVendedores.Delete;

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
  VEN_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    VEN_CODIGO:=Req.ContentFields.Field('VEN_CODIGO').AsInteger;
    if VEN_CODIGO.ToString='0' then Exit;
    //raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(localizar) '+VEN_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select VEN_CODIGO, VEN_COMISSAO, VEN_COMISSAOTIPO, VEN_SALARIOBASE, VEN_NOME from VENDEDORES where VEN_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=VEN_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Registro não localizado.');

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.Query1.ToJSONObject);
    Result:=Retorno;

    DM.Query1.Close;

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

function Combo(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, TodosObj: TJSONObject;
  Listagem: TJSONArray;
  Todos: Boolean;
begin
  try
    Todos:=Req.ContentFields.Field('todos').AsBoolean;

    FormMain.Logar(PrefixLog+'(combo)');

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    if Todos then
    DM.Query1.SQL.Add('select ''TODOS'' as "VALUE", ''TODOS'' as "LABEL", 0 as SORTORDER from RDB$DATABASE union '+
      'select cast(VEN_CODIGO as varchar(15)) as "VALUE", VEN_NOME as "LABEL", 1 as SORTORDER from VENDEDORES where VEN_STATUS=''A'' order by 3, 2') else
    DM.Query1.SQL.Add('select cast(VEN_CODIGO as varchar(15)) as "VALUE", VEN_NOME as "LABEL" from VENDEDORES where VEN_STATUS=''A'' order by VEN_NOME');
    DM.Query1.Open;

    Listagem:=TJSONArray.Create;
    Listagem:=DM.Query1.ToJSONArray;
    DM.Query1.Close;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Listagem);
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

function Saldo(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//saldo do vendedor do usuario logado (USUEMP.USE_VENDEDOR), usado na transferencia de caixa.
var
  Retorno: TJSONObject;
  VEN_CODIGO: Integer;
begin
  try
    VEN_CODIGO:=VendedorUsuario(DM,Req);
    if VEN_CODIGO=0 then
    raise Exception.Create('O seu usuário não está ligado a um vendedor ativo nesta empresa. O administrador informa o vendedor em Empresas do Usuário.');

    FormMain.Logar(PrefixLog+'(saldo) '+VEN_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select VEN_CODIGO, VEN_NOME, VEN_SALDOATUAL from VENDEDORES where VEN_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=VEN_CODIGO;
    DM.Query1.Open;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',DM.Query1.ToJSONObject);
    DM.Query1.Close;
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

function VendedorDoUsuarioLogado(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op usuario: o vendedor do usuario logado na empresa (VEN_CODIGO e VEN_NOME; VEN_CODIGO=0 se ele nao for vendedor ativo).
//As telas usam como padrao do campo vendedor, como o DM.UsuarioVendedor do Firenet.
var
  Retorno, Dados: TJSONObject;
  VEN_CODIGO: Integer;
  VEN_NOME: String;
begin
  try
    VEN_CODIGO:=VendedorUsuario(DM,Req,VEN_NOME);
    Dados:=TJSONObject.Create;
    Dados.AddPair('VEN_CODIGO',TJSONNumber.Create(VEN_CODIGO));
    Dados.AddPair('VEN_NOME',VEN_NOME);
    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Dados);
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
  FormVendedoresFast: TFormVendedoresFast;
begin
  Result:=nil;
  Retorno:=nil;
  Usuario:=nil;
  FormVendedoresFast:=nil;
  try
    FormMain.Logar(PrefixLog+'(relatorio)');

    Usuario:=GetUserFromToken(Req);

    DM.TBEmpresa.Close;
    DM.TBEmpresa.ParamByName('codigo').AsInteger:=1;
    DM.TBEmpresa.Open;

    FormVendedoresFast:=TFormVendedoresFast.Create(nil);
    try
      //conexao da requisicao (a do .dfm aponta para o DM de projeto, que pode ser de outra empresa).
      FormVendedoresFast.TR01.Connection:=DM.FDConnection1;
      FormVendedoresFast.QY01.Connection:=DM.FDConnection1;
      FormVendedoresFast.QY01.Close;
      FormVendedoresFast.QY01.Open;
      FormVendedoresFast.frxReport1.Variables['TITULO'] :=QuotedStr('Vendedores');
      CarregarLogoSVGFast(DM,FormVendedoresFast.frxReport1);
      FormVendedoresFast.frxReport1.Variables['USUARIO']:=QuotedStr(Usuario.GetValue<String>('USU_APELIDO'));
      FormVendedoresFast.frxReport1.Variables['HEADER1']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
      FormVendedoresFast.frxReport1.Variables['HEADER2']:=QuotedStr(DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
      FormVendedoresFast.frxReport1.Variables['HEADER3']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);

      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','N');
      Retorno.AddPair('msg',ExportarRelatorioBase64(FormVendedoresFast.frxReport1,FormVendedoresFast.frxPDFExport1));
      Result:=Retorno;
    finally
      FreeAndNil(FormVendedoresFast);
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