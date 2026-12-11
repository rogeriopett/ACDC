//Atualizacoes:
//2026.11.29 - Relatorios do ClientesRel do Firenet (rel01..rel13, ClientesFast), em PDF base64.
//2026.11.29 - Inserir: CLI_DTNASC gravava a data de nascimento do conjuge (CLI_CONJUGEDTNASC).
//2026.11.29 - op alterarsenha (FormClientesAlterarSenha do Firenet, MD5) e buscarfornecedor (Buscar do Cadastro de Fornecedores).
//2026.11.29 - Inserir grava a senha padrao do Firenet (MD5 de 'RUNTIME') em vez de '1234' puro; o CLI_PASSWORD nao vai mais para o front (ClienteJSON).
//2026.11.29 - Controle de acessos: funcoes registradas no RegistrarRotas (RegistrarFuncao); listar e localizar ficam livres.
//2026.11.30 - Libera o objeto do GetUserFromToken no fim das funcoes que o usam (vazava memoria a cada chamada).
//2026.12.04 - CLI_FRETE gravado com Trim, sem o San (ele tirava os parenteses das opcoes novas 3 - REMETENTE (PROPRIO) e 4 - DESTINATARIO (PROPRIO)).
unit Firenet.Clientes;

interface

uses Horse, System.JSON, System.SysUtils, DataSet.Serialize, Main, DataModFirenet, System.Variants;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Localizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Parametros(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Bloquear(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Limite(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Reposicoes(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function AlterarSenha(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function BuscarFornecedor(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Relatorio(DM: TDMFirenet; Req: THorseRequest; Numero: Integer): TJSONObject;
function SenhaMD5(const Senha: String): String;
function ClienteJSON(DM: TDMFirenet): TJSONObject;

const
  PrefixLog='FIRENET.CLIENTES: ';
  Campos='CLI_BAIRRO, CLI_CEP, CLI_CIDADE, CLI_CODIGO, CLI_CONDICAO, CLI_CONTATO, CLI_CNPJ, CLI_CPF, CLI_DTATUALIZACAO, CLI_EMAIL, '+
    'CLI_ENDERECO, CLI_ESTADO, CLI_FANTASIA, CLI_FONE1, CLI_FONE2, CLI_FONE3, CLI_NOME, CLI_NUMERO, CLI_REPOSICOES, CLI_STATUS, CLI_TIPOCONSUMIDOR, '+
    'CLI_TIPOPESSOA, CLI_VENDEDOR, CPG_DESCRICAO, CPG_FORMAPAGTO, CPG_MEIOPAGAMENTO';

implementation
uses Funcoes, Acessos, ClientesFast, System.StrUtils, FireDAC.Comp.Client, frxClass, System.Hash;

procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/clientes', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar, localizar e as leituras usadas por outras telas.
  RegistrarFuncao('firenet/clientes','visualizar','Clientes','Visualizar');
  RegistrarFuncao('firenet/clientes','atualizar', 'Clientes','Editar');
  RegistrarFuncao('firenet/clientes','inserir',   'Clientes','Incluir');
  RegistrarFuncao('firenet/clientes','excluir',   'Clientes','Excluir');
  RegistrarFuncao('firenet/clientes','bloquear',  'Clientes','Alterar bloquear venda');
  RegistrarFuncao('firenet/clientes','limite',    'Clientes','Alterar limite');
  RegistrarFuncao('firenet/clientes','reposicoes','Clientes','Alterar reposições');
  RegistrarFuncao('firenet/clientes','alterarsenha','Clientes','Alterar senha');
  RegistrarFuncao('firenet/clientes','buscarfornecedor','Clientes','Buscar do cadastro de fornecedores');
  RegistrarFuncao('firenet/clientes','rel01',     'Clientes','Relatório por ramo de atividade');
  RegistrarFuncao('firenet/clientes','rel02',     'Clientes','Relatório por cidade');
  RegistrarFuncao('firenet/clientes','rel03',     'Clientes','Relatório dos que nunca compraram');
  RegistrarFuncao('firenet/clientes','rel04',     'Clientes','Relatório sem compras no período');
  RegistrarFuncao('firenet/clientes','rel05',     'Clientes','Relatório por mailing');
  RegistrarFuncao('firenet/clientes','rel06',     'Clientes','Relatório por local de trabalho');
  RegistrarFuncao('firenet/clientes','rel07',     'Clientes','Relatório por local de estudo');
  RegistrarFuncao('firenet/clientes','rel08',     'Clientes','Relatório por estado');
  RegistrarFuncao('firenet/clientes','rel09',     'Clientes','Relatório de devedores acima do limite');
  RegistrarFuncao('firenet/clientes','rel10',     'Clientes','Relatório de devedores a mais de x dias');
  RegistrarFuncao('firenet/clientes','rel11',     'Clientes','Relatório de aniversariantes');
  RegistrarFuncao('firenet/clientes','rel12',     'Clientes','Relatório de classificação');
  RegistrarFuncao('firenet/clientes','rel13',     'Clientes','Relatório de reposições');
  FormMain.Logar(PrefixLog+'Registrou rotas.');
end;

procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  DM: TDMFirenet;
  Retorno: TJSONObject;
  Operacao, Empresa: String;
  NumRel: Integer;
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

      //relatorios: so rel01..rel13 exatos (cada um e uma funcao no controle de acessos).
      NumRel:=StrToIntDef(Copy(Operacao,4,2),0);
      if (NumRel<1) or (NumRel>13) or (Operacao<>Format('rel%.2d',[NumRel])) then NumRel:=0;

      if Operacao='listar'     then Res.Send( Listar(DM,Req)     ).Status(200) else
      if Operacao='visualizar' then Res.Send( Visualizar(DM,Req) ).Status(200) else
      if Operacao='atualizar'  then Res.Send( Atualizar(DM,Req)  ).Status(200) else
      if Operacao='inserir'    then Res.Send( Inserir(DM,Req)    ).Status(200) else
      if Operacao='excluir'    then Res.Send( Excluir(DM,Req)    ).Status(200) else
      if Operacao='localizar'  then Res.Send( Localizar(DM,Req)  ).Status(200) else
      if Operacao='parametros' then Res.Send( Parametros(DM,Req) ).Status(200) else
      if Operacao='bloquear'   then Res.Send( Bloquear(DM,Req)   ).Status(200) else
      if Operacao='limite'     then Res.Send( Limite(DM,Req)     ).Status(200) else
      if Operacao='reposicoes' then Res.Send( Reposicoes(DM,Req) ).Status(200) else
      if Operacao='alterarsenha'     then Res.Send( AlterarSenha(DM,Req)     ).Status(200) else
      if Operacao='buscarfornecedor' then Res.Send( BuscarFornecedor(DM,Req) ).Status(200) else
      if NumRel>0              then Res.Send( Relatorio(DM,Req,NumRel) ).Status(200) else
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
  Pagina, Registros, Skip, CLI_CODIGO: Integer;
  Where, CLI_CNPJ, CLI_CONTATO, CLI_CPF, CLI_DESCRICAO, CLI_EMAIL, CLI_NOME: String;
  Listagem: TJSONArray;
  Retorno: TJSONObject;
begin
  try
    Pagina     :=Req.ContentFields.Field('pagina').AsInteger;
    CLI_CNPJ   :=San(Req.ContentFields.Field('CLI_CNPJ').AsString);
    CLI_CODIGO :=Req.ContentFields.Field('CLI_CODIGO').AsInteger;
    CLI_CONTATO:=San(Req.ContentFields.Field('CLI_CONTATO').AsString);
    CLI_CPF    :=San(Req.ContentFields.Field('CLI_CPF').AsString);
    CLI_EMAIL  :=San(Req.ContentFields.Field('CLI_EMAIL').AsString);
    CLI_NOME   :=San(Req.ContentFields.Field('CLI_NOME').AsString);
    Where:='';
    if CLI_CNPJ<>''    then Where:=Where+' and CLI_CNPJ like '+QuotedStr(CLI_CNPJ+'%');
    if CLI_CODIGO<>0   then Where:=Where+' and CLI_CODIGO='+CLI_CODIGO.ToString;
    if CLI_CONTATO<>'' then Where:=Where+' and CLI_CONTATO like '+QuotedStr(CLI_CONTATO+'%');
    if CLI_CPF<>''     then Where:=Where+' and CLI_CPF like '+QuotedStr(CLI_CPF+'%');
    if CLI_EMAIL<>''   then Where:=Where+' and CLI_EMAIL like '+QuotedStr(CLI_EMAIL+'%');
    if CLI_NOME<>''    then Where:=Where+' and CLI_NOME like '+QuotedStr(CLI_NOME+'%');

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+CLI_CODIGO.ToString+', NOME: '+CLI_NOME);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from CLIENTES left join CONDICOES on CPG_CODIGO=CLI_CONDICAO where 1=1 '+Where+' order by CLI_NOME');
    FormMain.Logar(PrefixLog+DM.Query1.SQL.Text);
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
  CLI_CODIGO: Integer;
begin
  try
    CLI_CODIGO:=Req.ContentFields.Field('CLI_CODIGO').AsInteger;

    FormMain.Logar(PrefixLog+'(visualizar) '+CLI_CODIGO.ToString);

    DM.TBClientes.Close;
    DM.TBClientes.ParamByName('codigo').AsInteger:=CLI_CODIGO;
    DM.TBClientes.Open;
    if DM.TBClientes.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    Registro:=ClienteJSON(DM);
    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Registro);

    DM.TBClientes.Close;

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
  CLI_CODIGO: Integer;
  CLI_NOME: String;
begin
  Usuario:=nil;
  try
    CLI_CODIGO:=Req.ContentFields.Field('CLI_CODIGO').AsInteger;
    CLI_NOME:=San(Req.ContentFields.Field('CLI_NOME').AsString);

    Obrigatorio(CLI_CODIGO.ToString,'Código','0');
    Obrigatorio(CLI_NOME,'Nome');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(atualizar) '+CLI_CODIGO.ToString);

    DM.TBClientes.Close;
    DM.TBClientes.ParamByName('codigo').AsInteger:=CLI_CODIGO;
    DM.TBClientes.Open;
    if DM.TBClientes.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBClientes.Edit;
    DM.TBClientesCLI_AFE.Value                :=San(Req.ContentFields.Field('CLI_AFE').AsString);
    DM.TBClientesCLI_ALVARA.Value             :=San(Req.ContentFields.Field('CLI_ALVARA').AsString);
    DM.TBClientesCLI_ALVARASANITARIO.Value    :=San(Req.ContentFields.Field('CLI_ALVARASANITARIO').AsString);
    DM.TBClientesCLI_ATIVIDADE.Value          :=Req.ContentFields.Field('CLI_ATIVIDADE').AsInteger;
    DM.TBClientesCLI_ATUALIZAR.Value          :='S';
    DM.TBClientesCLI_BAIRRO.Value             :=San(Req.ContentFields.Field('CLI_BAIRRO').AsString);
    DM.TBClientesCLI_BAIRROCOB.Value          :=San(Req.ContentFields.Field('CLI_BAIRROCOB').AsString);
    //DM.TBClientesCLI_BLOQUEARVENDA.Value      :='N';
    DM.TBClientesCLI_CEP.Value                :=FormatarCEP(Req.ContentFields.Field('CLI_CEP').AsString);
    DM.TBClientesCLI_CEPCOB.Value             :=FormatarCEP(Req.ContentFields.Field('CLI_CEPCOB').AsString);
    DM.TBClientesCLI_CIDADE.Value             :=San(Req.ContentFields.Field('CLI_CIDADE').AsString);
    DM.TBClientesCLI_CIDADECOB.Value          :=San(Req.ContentFields.Field('CLI_CIDADECOB').AsString);
    DM.TBClientesCLI_CIDADECODIGO.Value       :=Req.ContentFields.Field('CLI_CIDADECODIGO').AsInteger;
    DM.TBClientesCLI_CIDADECODIGOCOB.Value    :=Req.ContentFields.Field('CLI_CIDADECODIGOCOB').AsInteger;
    DM.TBClientesCLI_CLASSIFICACAO.Value      :=San(Req.ContentFields.Field('CLI_CLASSIFICACAO').AsString);
    DM.TBClientesCLI_CNPJ.Value               :=FormatarCPFCNPJ(Req.ContentFields.Field('CLI_CNPJ').AsString);
    DM.TBClientesCLI_CNPJCOB.Value            :=FormatarCPFCNPJ(Req.ContentFields.Field('CLI_CNPJCOB').AsString);
    DM.TBClientesCLI_CNS.Value                :=San(Req.ContentFields.Field('CLI_CNS').AsString);
    //DM.TBClientesCLI_CODIGO.Value:=
    DM.TBClientesCLI_COMPLEMENTO.Value        :=San(Req.ContentFields.Field('CLI_COMPLEMENTO').AsString);
    DM.TBClientesCLI_COMPLEMENTOCOB.Value     :=San(Req.ContentFields.Field('CLI_COMPLEMENTOCOB').AsString);
    DM.TBClientesCLI_CONDICAO.Value           :=Req.ContentFields.Field('CLI_CONDICAO').AsInteger;
    DM.TBClientesCLI_CONJUGE.Value            :=San(Req.ContentFields.Field('CLI_CONJUGE').AsString);
    DM.TBClientesCLI_CONJUGECPF.Value         :=FormatarCPFCNPJ(Req.ContentFields.Field('CLI_CONJUGECPF').AsString);
    DM.TBClientesCLI_CONJUGEDTNASC.Clear;
    if Req.ContentFields.Field('CLI_CONJUGEDTNASC').AsString<>'' then
    DM.TBClientesCLI_CONJUGEDTNASC.Value      :=Req.ContentFields.Field('CLI_CONJUGEDTNASC').AsDate;
    DM.TBClientesCLI_CONJUGERG.Value          :=San(Req.ContentFields.Field('CLI_CONJUGERG').AsString);
    DM.TBClientesCLI_CONTATO.Value            :=San(Req.ContentFields.Field('CLI_CONTATO').AsString);
    DM.TBClientesCLI_CONTRIBUINTEICMS.Value   :=San(Req.ContentFields.Field('CLI_CONTRIBUINTEICMS').AsString);
    DM.TBClientesCLI_CPF.Value                :=FormatarCPFCNPJ(Req.ContentFields.Field('CLI_CPF').AsString);
    DM.TBClientesCLI_DESCONTO.Value           :=Req.ContentFields.Field('CLI_DESCONTO').AsExtended;
    DM.TBClientesCLI_DIACOBRANCA.Value        :=Req.ContentFields.Field('CLI_DIACOBRANCA').AsInteger;
    DM.TBClientesCLI_DTATUALIZACAO.Value      :=Date;
    //DM.TBClientesCLI_DTCADASTRO.Value         :=Date;
    DM.TBClientesCLI_DTNASC.Clear;
    if Req.ContentFields.Field('CLI_DTNASC').AsString<>'' then
    DM.TBClientesCLI_DTNASC.Value             :=Req.ContentFields.Field('CLI_DTNASC').AsDate;
    DM.TBClientesCLI_DTOBITO.Clear;
    if Req.ContentFields.Field('CLI_DTOBITO').AsString<>'' then
    DM.TBClientesCLI_DTOBITO.Value            :=Req.ContentFields.Field('CLI_DTOBITO').AsDate;
    DM.TBClientesCLI_EMAIL.Value              :=San(Req.ContentFields.Field('CLI_EMAIL').AsString);
    DM.TBClientesCLI_EMAIL2.Value             :=San(Req.ContentFields.Field('CLI_EMAIL2').AsString);
    DM.TBClientesCLI_ENDERECO.Value           :=San(Req.ContentFields.Field('CLI_ENDERECO').AsString);
    DM.TBClientesCLI_ENDERECOCOB.Value        :=San(Req.ContentFields.Field('CLI_ENDERECOCOB').AsString);
    DM.TBClientesCLI_ENQUADRAMENTO.Value      :=San(Req.ContentFields.Field('CLI_ENQUADRAMENTO').AsString);
    DM.TBClientesCLI_ESTADO.Value             :=San(Req.ContentFields.Field('CLI_ESTADO').AsString);
    DM.TBClientesCLI_ESTADOCIVIL.Value        :=San(Req.ContentFields.Field('CLI_ESTADOCIVIL').AsString);
    DM.TBClientesCLI_ESTADOCOB.Value          :=San(Req.ContentFields.Field('CLI_ESTADOCOB').AsString);
    DM.TBClientesCLI_ESTADOCODIGO.Value       :=Req.ContentFields.Field('CLI_ESTADOCODIGO').AsInteger;
    DM.TBClientesCLI_ESTADOCODIGOCOB.Value    :=Req.ContentFields.Field('CLI_ESTADOCODIGOCOB').AsInteger;
    DM.TBClientesCLI_FANTASIA.Value           :=San(Req.ContentFields.Field('CLI_FANTASIA').AsString);
    DM.TBClientesCLI_FONE0800.Value           :=San(Req.ContentFields.Field('CLI_FONE0800').AsString);
    DM.TBClientesCLI_FONE1.Value              :=FormatarFone(Req.ContentFields.Field('CLI_FONE1').AsString);
    DM.TBClientesCLI_FONE2.Value              :=FormatarFone(Req.ContentFields.Field('CLI_FONE2').AsString);
    DM.TBClientesCLI_FONE3.Value              :=FormatarFone(Req.ContentFields.Field('CLI_FONE3').AsString);
    DM.TBClientesCLI_FRETE.Value              :=Trim(Req.ContentFields.Field('CLI_FRETE').AsString);
    DM.TBClientesCLI_HRATUALIZACAO.Value      :=Time;
    //DM.TBClientesCLI_HRCADASTRO.Value         :=Time;
    DM.TBClientesCLI_IDESTRANGEIRO.Value      :=San(Req.ContentFields.Field('CLI_IDESTRANGEIRO').AsString);
    DM.TBClientesCLI_IE.Value                 :=San(Req.ContentFields.Field('CLI_IE').AsString);
    DM.TBClientesCLI_IECOB.Value              :=San(Req.ContentFields.Field('CLI_IECOB').AsString);
    DM.TBClientesCLI_IM.Value                 :=Req.ContentFields.Field('CLI_IM').AsInteger;
    //DM.TBClientesCLI_LIMITECREDITO.Value      :=Req.ContentFields.Field('CLI_LIMITECREDITO').AsExtended;
    DM.TBClientesCLI_LOCALTRABALHO.Value      :=Req.ContentFields.Field('CLI_LOCALTRABALHO').AsInteger;
    DM.TBClientesCLI_LOCALESTUDA.Value        :=Req.ContentFields.Field('CLI_LOCALESTUDA').AsInteger;
    DM.TBClientesCLI_MAE.Value                :=San(Req.ContentFields.Field('CLI_MAE').AsString);
    DM.TBClientesCLI_MAEEMAIL.Value           :=San(Req.ContentFields.Field('CLI_MAEEMAIL').AsString);
    DM.TBClientesCLI_MAEFONE.Value            :=FormatarFone(Req.ContentFields.Field('CLI_MAEFONE').AsString);
    DM.TBClientesCLI_MAILING.Value            :=Req.ContentFields.Field('CLI_MAILING').AsInteger;
    DM.TBClientesCLI_MENSALISTA.Value         :=San(Req.ContentFields.Field('CLI_MENSALISTA').AsString);
    DM.TBClientesCLI_MSN.Value                :=San(Req.ContentFields.Field('CLI_MSN').AsString);
    DM.TBClientesCLI_NATURALIDADE.Value       :=San(Req.ContentFields.Field('CLI_NATURALIDADE').AsString);
    DM.TBClientesCLI_NEXTEL.Value             :=San(Req.ContentFields.Field('CLI_NEXTEL').AsString);
    DM.TBClientesCLI_NOME.Value               :=CLI_NOME;
    DM.TBClientesCLI_NUMERO.Value             :=San(Req.ContentFields.Field('CLI_NUMERO').AsString);
    DM.TBClientesCLI_NUMEROCOB.Value          :=San(Req.ContentFields.Field('CLI_NUmEROCOB').AsString);
    DM.TBClientesCLI_OBITO.Value              :=San(Req.ContentFields.Field('CLI_OBITO').AsString);
    DM.TBClientesCLI_OBSERVACOES.Value        :=San(Req.ContentFields.Field('CLI_OBSERVACOES').AsString,0);
    DM.TBClientesCLI_ORIENTACAOCOBRANCA.Value :=San(Req.ContentFields.Field('CLI_ORIENTACAOCOBRANCA').AsString);
    DM.TBClientesCLI_PAI.Value                :=San(Req.ContentFields.Field('CLI_PAI').AsString);
    DM.TBClientesCLI_PAIEMAIL.Value           :=San(Req.ContentFields.Field('CLI_PAIEMAIL').AsString);
    DM.TBClientesCLI_PAIFONE.Value            :=FormatarFone(Req.ContentFields.Field('CLI_PAIFONE').AsString);
    DM.TBClientesCLI_PAIS.Value               :=San(Req.ContentFields.Field('CLI_PAIS').AsString);
    DM.TBClientesCLI_PAISCOB.Value            :=San(Req.ContentFields.Field('CLI_PAISCOB').AsString);
    DM.TBClientesCLI_PAISCODIGO.Value         :=Req.ContentFields.Field('CLI_PAISCODIGO').AsInteger;
    DM.TBClientesCLI_PAISCODIGOCOB.Value      :=Req.ContentFields.Field('CLI_PAISCODIGOCOB').AsInteger;
    //DM.TBClientesCLI_PASSWORD.Value           :='1234';
    //DM.TBClientesCLI_PONTOS.Value             :=0;
    DM.TBClientesCLI_PROFISSAO.Value          :=San(Req.ContentFields.Field('CLI_PROFISSAO').AsString);
    DM.TBClientesCLI_RECEBEAVISOS.Value       :=San(Req.ContentFields.Field('CLI_RECEBEAVISOS').AsString);
    DM.TBClientesCLI_REGPROFISSIONAL.Value    :=San(Req.ContentFields.Field('CLI_REGPROFISSIONAL').AsString);
    DM.TBClientesCLI_RG.Value                 :=San(Req.ContentFields.Field('CLI_RG').AsString);
    DM.TBClientesCLI_SAME.Value               :=San(Req.ContentFields.Field('CLI_SAME').AsString);
    DM.TBClientesCLI_SETOR.Value              :=Req.ContentFields.Field('CLI_SETOR').AsInteger;
    DM.TBClientesCLI_SEXO.Value               :=San(Req.ContentFields.Field('CLI_SEXO').AsString);
    DM.TBClientesCLI_SITE.Value               :=San(Req.ContentFields.Field('CLI_SITE').AsString);
    DM.TBClientesCLI_STATUS.Value             :=San(Req.ContentFields.Field('CLI_STATUS').AsString);
    DM.TBClientesCLI_SUFRAMA.Value            :=San(Req.ContentFields.Field('CLI_SUFRAMA').AsString);
    DM.TBClientesCLI_TABELAPRECO.Value        :=San(Req.ContentFields.Field('CLI_TABELAPRECO').AsString);
    DM.TBClientesCLI_TAXA.Value               :=Req.ContentFields.Field('CLI_TAXA').AsInteger;
    DM.TBClientesCLI_TELEVENDA.Value          :=Req.ContentFields.Field('CLI_TELEVENDA').AsInteger;
    DM.TBClientesCLI_TIPOCLIENTE.Value        :=San(Req.ContentFields.Field('CLI_TIPOCLIENTE').AsString);
    DM.TBClientesCLI_TIPOCONSUMIDOR.Value     :=San(Req.ContentFields.Field('CLI_TIPOCONSUMIDOR').AsString);
    DM.TBClientesCLI_TIPOPESSOA.Value         :=San(Req.ContentFields.Field('CLI_TIPOPESSOA').AsString);
    DM.TBClientesCLI_TRANSPORTADORA.Value     :=Req.ContentFields.Field('CLI_TRANSPORTADORA').AsInteger;
    DM.TBClientesCLI_USUARIO.Value            :=Usuario.GetValue<String>('USU_APELIDO');
    DM.TBClientesCLI_VENDEDOR.Value           :=Req.ContentFields.Field('CLI_VENDEDOR').AsInteger;
    DM.TBClientes.Post;

    Registro:=ClienteJSON(DM);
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
  CLI_NOME: String;
begin
  Usuario:=nil;
  try
    CLI_NOME:=Trim(San(Req.ContentFields.Field('CLI_NOME').AsString));

    Obrigatorio(CLI_NOME,'Nome');

    Usuario:=GetUserFromToken(Req);

    FormMain.Logar(PrefixLog+'(inserir) ');

    DM.TBClientes.Open;
    DM.TBClientes.Insert;
    DM.TBClientesCLI_AFE.Value                :=San(Req.ContentFields.Field('CLI_AFE').AsString);
    DM.TBClientesCLI_ALVARA.Value             :=San(Req.ContentFields.Field('CLI_ALVARA').AsString);
    DM.TBClientesCLI_ALVARASANITARIO.Value    :=San(Req.ContentFields.Field('CLI_ALVARASANITARIO').AsString);
    DM.TBClientesCLI_ATIVIDADE.Value          :=Req.ContentFields.Field('CLI_ATIVIDADE').AsInteger;
    DM.TBClientesCLI_ATUALIZAR.Value          :='S';
    DM.TBClientesCLI_BAIRRO.Value             :=San(Req.ContentFields.Field('CLI_BAIRRO').AsString);
    DM.TBClientesCLI_BAIRROCOB.Value          :=San(Req.ContentFields.Field('CLI_BAIROCOB').AsString);
    DM.TBClientesCLI_BLOQUEARVENDA.Value      :='N';
    DM.TBClientesCLI_CEP.Value                :=FormatarCEP(Req.ContentFields.Field('CLI_CEP').AsString);
    DM.TBClientesCLI_CEPCOB.Value             :=FormatarCEP(Req.ContentFields.Field('CLI_CEPCOB').AsString);
    DM.TBClientesCLI_CIDADE.Value             :=San(Req.ContentFields.Field('CLI_CIDADE').AsString);
    DM.TBClientesCLI_CIDADECOB.Value          :=San(Req.ContentFields.Field('CLI_CIDADECOB').AsString);
    DM.TBClientesCLI_CIDADECODIGO.Value       :=Req.ContentFields.Field('CLI_CIDADECODIGO').AsInteger;
    DM.TBClientesCLI_CIDADECODIGOCOB.Value    :=Req.ContentFields.Field('CLI_CIDADECODIGOCOB').AsInteger;
    DM.TBClientesCLI_CLASSIFICACAO.Value      :=San(Req.ContentFields.Field('CLI_CLASSIFICACAO').AsString);
    DM.TBClientesCLI_CNPJ.Value               :=FormatarCPFCNPJ(Req.ContentFields.Field('CLI_CNPJ').AsString);
    DM.TBClientesCLI_CNPJCOB.Value            :=FormatarCPFCNPJ(Req.ContentFields.Field('CLI_CNPJCOB').AsString);
    DM.TBClientesCLI_CNS.Value                :=San(Req.ContentFields.Field('CLI_CNS').AsString);
    //DM.TBClientesCLI_CODIGO.Value:=
    DM.TBClientesCLI_COMPLEMENTO.Value        :=San(Req.ContentFields.Field('CLI_COMPLEMENTO').AsString);
    DM.TBClientesCLI_COMPLEMENTOCOB.Value     :=San(Req.ContentFields.Field('CLI_COMPLEMENTOCOB').AsString);
    DM.TBClientesCLI_CONDICAO.Value           :=Req.ContentFields.Field('CLI_CONDICAO').AsInteger;
    DM.TBClientesCLI_CONJUGE.Value            :=San(Req.ContentFields.Field('CLI_CONJUGE').AsString);
    DM.TBClientesCLI_CONJUGECPF.Value         :=FormatarCPFCNPJ(Req.ContentFields.Field('CLI_CONJUGECPF').AsString);
    DM.TBClientesCLI_CONJUGEDTNASC.Clear;
    if Req.ContentFields.Field('CLI_CONJUGEDTNASC').AsString<>'' then
    DM.TBClientesCLI_CONJUGEDTNASC.Value      :=Req.ContentFields.Field('CLI_CONJUGEDTNASC').AsDate;
    DM.TBClientesCLI_CONJUGERG.Value          :=San(Req.ContentFields.Field('CLI_CONJUGERG').AsString);
    DM.TBClientesCLI_CONTATO.Value            :=San(Req.ContentFields.Field('CLI_CONTATO').AsString);
    DM.TBClientesCLI_CONTRIBUINTEICMS.Value   :=San(Req.ContentFields.Field('CLI_CONTRIBUINTEICMS').AsString);
    DM.TBClientesCLI_CPF.Value                :=FormatarCPFCNPJ(Req.ContentFields.Field('CLI_CPF').AsString);
    DM.TBClientesCLI_DESCONTO.Value           :=Req.ContentFields.Field('CLI_DESCONTO').AsExtended;
    DM.TBClientesCLI_DIACOBRANCA.Value        :=Req.ContentFields.Field('CLI_DIACOBRANCA').AsInteger;
    DM.TBClientesCLI_DTATUALIZACAO.Value      :=Date;
    DM.TBClientesCLI_DTCADASTRO.Value         :=Date;
    DM.TBClientesCLI_DIACOBRANCA.Value        :=Req.ContentFields.Field('CLI_DIACOBRANCA').AsInteger;
    DM.TBClientesCLI_DTNASC.Clear;
    if Req.ContentFields.Field('CLI_DTNASC').AsString<>'' then
    DM.TBClientesCLI_DTNASC.Value             :=Req.ContentFields.Field('CLI_DTNASC').AsDate;
    DM.TBClientesCLI_DTOBITO.Clear;
    if Req.ContentFields.Field('CLI_DTOBITO').AsString<>'' then
    DM.TBClientesCLI_DTOBITO.Value            :=Req.ContentFields.Field('CLI_DTOBITO').AsDate;
    DM.TBClientesCLI_EMAIL.Value              :=San(Req.ContentFields.Field('CLI_EMAIL').AsString);
    DM.TBClientesCLI_EMAIL2.Value             :=San(Req.ContentFields.Field('CLI_EMAIL2').AsString);
    DM.TBClientesCLI_ENDERECO.Value           :=San(Req.ContentFields.Field('CLI_ENDERECO').AsString);
    DM.TBClientesCLI_ENDERECOCOB.Value        :=San(Req.ContentFields.Field('CLI_ENDERECOCOB').AsString);
    DM.TBClientesCLI_ENQUADRAMENTO.Value      :=San(Req.ContentFields.Field('CLI_ENQUADRAMENTO').AsString);
    DM.TBClientesCLI_ESTADO.Value             :=San(Req.ContentFields.Field('CLI_ESTADO').AsString);
    DM.TBClientesCLI_ESTADOCIVIL.Value        :=San(Req.ContentFields.Field('CLI_ESTADOCIVIL').AsString);
    DM.TBClientesCLI_ESTADOCOB.Value          :=San(Req.ContentFields.Field('CLI_ESTADOCOB').AsString);
    DM.TBClientesCLI_ESTADOCODIGO.Value       :=Req.ContentFields.Field('CLI_ESTADOCODIGO').AsInteger;
    DM.TBClientesCLI_ESTADOCODIGOCOB.Value    :=Req.ContentFields.Field('CLI_ESTADOCODIGOCOB').AsInteger;
    DM.TBClientesCLI_FANTASIA.Value           :=San(Req.ContentFields.Field('CLI_FANTASIA').AsString);
    DM.TBClientesCLI_FONE0800.Value           :=San(Req.ContentFields.Field('CLI_FONE0800').AsString);
    DM.TBClientesCLI_FONE1.Value              :=FormatarFone(Req.ContentFields.Field('CLI_FONE1').AsString);
    DM.TBClientesCLI_FONE2.Value              :=FormatarFone(Req.ContentFields.Field('CLI_FONE2').AsString);
    DM.TBClientesCLI_FONE3.Value              :=FormatarFone(Req.ContentFields.Field('CLI_FONE3').AsString);
    DM.TBClientesCLI_FRETE.Value              :=Trim(Req.ContentFields.Field('CLI_FRETE').AsString);
    DM.TBClientesCLI_HRATUALIZACAO.Value      :=Time;
    DM.TBClientesCLI_HRCADASTRO.Value         :=Time;
    DM.TBClientesCLI_IDESTRANGEIRO.Value      :=San(Req.ContentFields.Field('CLI_IDESTRANGEIRO').AsString);
    DM.TBClientesCLI_IE.Value                 :=San(Req.ContentFields.Field('CLI_IE').AsString);
    DM.TBClientesCLI_IECOB.Value              :=San(Req.ContentFields.Field('CLI_IECOB').AsString);
    DM.TBClientesCLI_IM.Value                 :=Req.ContentFields.Field('CLI_IM').AsInteger;
    DM.TBClientesCLI_LIMITECREDITO.Value      :=Req.ContentFields.Field('CLI_LIMITECREDITO').AsExtended;
    DM.TBClientesCLI_LOCALTRABALHO.Value      :=Req.ContentFields.Field('CLI_LOCALTRABALHO').AsInteger;
    DM.TBClientesCLI_LOCALESTUDA.Value        :=Req.ContentFields.Field('CLI_LOCALESTUDA').AsInteger;
    DM.TBClientesCLI_MAE.Value                :=San(Req.ContentFields.Field('CLI_MAE').AsString);
    DM.TBClientesCLI_MAEEMAIL.Value           :=San(Req.ContentFields.Field('CLI_MAEEMAIL').AsString);
    DM.TBClientesCLI_MAEFONE.Value            :=FormatarFone(Req.ContentFields.Field('CLI_MAEFONE').AsString);
    DM.TBClientesCLI_MAILING.Value            :=Req.ContentFields.Field('CLI_MAILING').AsInteger;
    DM.TBClientesCLI_MENSALISTA.Value         :=San(Req.ContentFields.Field('CLI_MENSALISTA').AsString);
    DM.TBClientesCLI_MSN.Value                :=San(Req.ContentFields.Field('CLI_MSN').AsString);
    DM.TBClientesCLI_NATURALIDADE.Value       :=San(Req.ContentFields.Field('CLI_NATURALIDADE').AsString);
    DM.TBClientesCLI_NEXTEL.Value             :=San(Req.ContentFields.Field('CLI_NEXTEL').AsString);
    DM.TBClientesCLI_NOME.Value               :=CLI_NOME;
    DM.TBClientesCLI_NUMERO.Value             :=San(Req.ContentFields.Field('CLI_NUMERO').AsString);
    DM.TBClientesCLI_NUMEROCOB.Value          :=San(Req.ContentFields.Field('CLI_NUmEROCOB').AsString);
    DM.TBClientesCLI_OBITO.Value              :=San(Req.ContentFields.Field('CLI_OBITO').AsString);
    DM.TBClientesCLI_OBSERVACOES.Value        :=San(Req.ContentFields.Field('CLI_OBSERVACOES').AsString,0);
    DM.TBClientesCLI_ORIENTACAOCOBRANCA.Value :=San(Req.ContentFields.Field('CLI_ORIENTACAOCOBRANCA').AsString);
    DM.TBClientesCLI_PAI.Value                :=San(Req.ContentFields.Field('CLI_PAI').AsString);
    DM.TBClientesCLI_PAIEMAIL.Value           :=San(Req.ContentFields.Field('CLI_PAIEMAIL').AsString);
    DM.TBClientesCLI_PAIFONE.Value            :=FormatarFone(Req.ContentFields.Field('CLI_PAIFONE').AsString);
    DM.TBClientesCLI_PAIS.Value               :=San(Req.ContentFields.Field('CLI_PAIS').AsString);
    DM.TBClientesCLI_PAISCOB.Value            :=San(Req.ContentFields.Field('CLI_PAISCOB').AsString);
    DM.TBClientesCLI_PAISCODIGO.Value         :=Req.ContentFields.Field('CLI_PAISCODIGO').AsInteger;
    DM.TBClientesCLI_PAISCODIGOCOB.Value      :=Req.ContentFields.Field('CLI_PAISCODIGOCOB').AsInteger;
    DM.TBClientesCLI_PASSWORD.Value           :=SenhaMD5('RUNTIME'); //senha padrao do Firenet (DataMod).
    DM.TBClientesCLI_PONTOS.Value             :=0;
    DM.TBClientesCLI_PROFISSAO.Value          :=San(Req.ContentFields.Field('CLI_PROFISSAO').AsString);
    DM.TBClientesCLI_RECEBEAVISOS.Value       :=San(Req.ContentFields.Field('CLI_RECEBEAVISOS').AsString);
    DM.TBClientesCLI_REGPROFISSIONAL.Value    :=San(Req.ContentFields.Field('CLI_REGPROFISSIONAL').AsString);
    DM.TBClientesCLI_REPOSICOES.Value         :=0;
    DM.TBClientesCLI_RG.Value                 :=San(Req.ContentFields.Field('CLI_RG').AsString);
    DM.TBClientesCLI_SAME.Value               :=San(Req.ContentFields.Field('CLI_SAME').AsString);
    DM.TBClientesCLI_SETOR.Value              :=Req.ContentFields.Field('CLI_SETOR').AsInteger;
    DM.TBClientesCLI_SEXO.Value               :=San(Req.ContentFields.Field('CLI_SEXO').AsString);
    DM.TBClientesCLI_SITE.Value               :=San(Req.ContentFields.Field('CLI_SITE').AsString);
    DM.TBClientesCLI_STATUS.Value             :=San(Req.ContentFields.Field('CLI_STATUS').AsString);
    DM.TBClientesCLI_SUFRAMA.Value            :=San(Req.ContentFields.Field('CLI_SUFRAMA').AsString);
    DM.TBClientesCLI_TABELAPRECO.Value        :=San(Req.ContentFields.Field('CLI_TABELAPRECO').AsString);
    DM.TBClientesCLI_TAXA.Value               :=Req.ContentFields.Field('CLI_TAXA').AsInteger;
    DM.TBClientesCLI_TELEVENDA.Value          :=Req.ContentFields.Field('CLI_TELEVENDA').AsInteger;
    DM.TBClientesCLI_TIPOCLIENTE.Value        :=San(Req.ContentFields.Field('CLI_TIPOCLIENTE').AsString);
    DM.TBClientesCLI_TIPOCONSUMIDOR.Value     :=San(Req.ContentFields.Field('CLI_TIPOCONSUMIDOR').AsString);
    DM.TBClientesCLI_TIPOPESSOA.Value         :=San(Req.ContentFields.Field('CLI_TIPOPESSOA').AsString);
    DM.TBClientesCLI_TRANSPORTADORA.Value     :=Req.ContentFields.Field('CLI_TRANSPORTADORA').AsInteger;
    DM.TBClientesCLI_USUARIO.Value            :=Usuario.GetValue<String>('USU_APELIDO');
    DM.TBClientesCLI_VENDEDOR.Value           :=Req.ContentFields.Field('CLI_VENDEDOR').AsInteger;
    DM.TBClientes.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',ClienteJSON(DM));

    DM.TBClientes.Close;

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
  CLI_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    CLI_CODIGO:=SoNumeros(Req.ContentFields.Field('CLI_CODIGO').AsString);
    if CLI_CODIGO=0 then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(excluir) '+CLI_CODIGO.ToString);

    DM.TBClientes.Close;
    DM.TBClientes.ParamByName('codigo').AsInteger:=CLI_CODIGO;
    DM.TBClientes.Open;
    if DM.TBClientes.IsEmpty then
    raise Exception.Create('Registro não encontrado.');

    DM.TBClientes.Delete;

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
  CLI_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    CLI_CODIGO:=Req.ContentFields.Field('CLI_CODIGO').AsInteger;
    if CLI_CODIGO.ToString='0' then
    raise Exception.Create('Código não informado');

    FormMain.Logar(PrefixLog+'(localizar) '+CLI_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select CLI_CEP, CLI_CODIGO, CLI_CONDICAO, CLI_CONTATO, CLI_NOME, CLI_TIPOCONSUMIDOR, CPG_DESCRICAO, CPG_FORMAPAGTO, CPG_MEIOPAGAMENTO '+
      'from CLIENTES left join CONDICOES on CPG_CODIGO=CLI_CONDICAO '+
      'where CLI_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=CLI_CODIGO;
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

function Parametros(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Registro: TJSONObject;
begin
  try
    FormMain.Logar(PrefixLog+'(params)');

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select PAR_CLI_VENDEDOR, PAR_CLI_TELEVENDA, PAR_CLI_ATIVIDADE, PAR_CLI_MAILING, PAR_NFETIPOCONSUMIDOR, PAR_LOCALPADRAO, PAR_LOCALESTUDAPADRAO, '+
      'PAR_CONDICAOPADRAO, PAR_TRANSPORTADORAPADRAO, PAR_TAXAPADRAO, PAR_CLI_BLOQUEARVENDA, PAR_LIMITECREDITO, PAR_FRETEPORCONTA, PAR_LOCALANEXOSCLIENTES, '+
      'PAR_CLIENTESANEXOSEMAIL, PAR_LOCALANEXOSFORNECEDORES, PAR_FORNECEDORESANEXOSEMAIL from PARAMETROS where PAR_CODIGO=1'
    );
    DM.Query1.Open;

    Registro:=DM.Query1.ToJSONObject;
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

function Bloquear(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Registro: TJSONObject;
  CLI_CODIGO: Integer;
begin
  try
    CLI_CODIGO:=Req.ContentFields.Field('CLI_CODIGO').AsInteger;

    FormMain.Logar(PrefixLog+'(bloquear) '+CLI_CODIGO.ToString);

    DM.TBClientes.Close;
    DM.TBClientes.ParamByName('codigo').AsInteger:=CLI_CODIGO;
    DM.TBClientes.Open;
    if DM.TBClientes.IsEmpty then
    raise Exception.Create('Cliente não encontrado.');

    DM.TBClientes.Edit;
    if DM.TBClientesCLI_BLOQUEARVENDA.Value='S' then
    DM.TBClientesCLI_BLOQUEARVENDA.Value:='N' else
    DM.TBClientesCLI_BLOQUEARVENDA.Value:='S';
    DM.TBClientes.Post;

    Registro:=ClienteJSON(DM);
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
end;

function Limite(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Registro: TJSONObject;
  CLI_CODIGO: Integer;
  CLI_LIMITECREDITO: Extended;
begin
  try
    CLI_CODIGO:=Req.ContentFields.Field('CLI_CODIGO').AsInteger;
    CLI_LIMITECREDITO:=Req.ContentFields.Field('CLI_LIMITECREDITO').AsExtended;

    FormMain.Logar(PrefixLog+'(limite) cliente: '+CLI_CODIGO.ToString+' limite: '+CLI_LIMITECREDITO.ToString);

    DM.TBClientes.Close;
    DM.TBClientes.ParamByName('codigo').AsInteger:=CLI_CODIGO;
    DM.TBClientes.Open;
    if DM.TBClientes.IsEmpty then
    raise Exception.Create('Cliente não encontrado.');

    DM.TBClientes.Edit;
    DM.TBClientesCLI_LIMITECREDITO.Value:=CLI_LIMITECREDITO;
    DM.TBClientes.Post;

    Registro:=ClienteJSON(DM);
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
end;

function Reposicoes(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Registro: TJSONObject;
  CLI_CODIGO: Integer;
  CLI_REPOSICOES: Integer;
begin
  try
    CLI_CODIGO:=Req.ContentFields.Field('CLI_CODIGO').AsInteger;
    CLI_REPOSICOES:=Req.ContentFields.Field('CLI_REPOSICOES').AsInteger;

    FormMain.Logar(PrefixLog+'(reposicoes) cliente: '+CLI_CODIGO.ToString+' reposições: '+CLI_REPOSICOES.ToString);

    DM.TBClientes.Close;
    DM.TBClientes.ParamByName('codigo').AsInteger:=CLI_CODIGO;
    DM.TBClientes.Open;
    if DM.TBClientes.IsEmpty then
    raise Exception.Create('Cliente não encontrado.');

    DM.TBClientes.Edit;
    DM.TBClientesCLI_REPOSICOES.Value:=CLI_REPOSICOES;
    DM.TBClientes.Post;

    Registro:=ClienteJSON(DM);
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
end;

//alterarsenha: igual ao FormClientesAlterarSenha do Firenet. CLI_PASSWORD = MD5 (hexa minusculo, como o MD5Print)
//da senha em ANSI (o MD5String do Firenet recebe AnsiString), para a mesma senha valer nos dois sistemas.
function AlterarSenha(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno: TJSONObject;
  CLI_CODIGO: Integer;
  Senha, Confirmacao: String;
begin
  try
    CLI_CODIGO :=Req.ContentFields.Field('CLI_CODIGO').AsInteger;
    Senha      :=Req.ContentFields.Field('SENHA').AsString;
    Confirmacao:=Req.ContentFields.Field('CONFIRMACAO').AsString;

    FormMain.Logar(PrefixLog+'(alterarsenha) cliente: '+CLI_CODIGO.ToString);

    if Senha='' then raise Exception.Create('Digite a nova senha.');
    if Senha<>Confirmacao then raise Exception.Create('Confirmação da nova senha não confere.');

    DM.TBClientes.Close;
    DM.TBClientes.ParamByName('codigo').AsInteger:=CLI_CODIGO;
    DM.TBClientes.Open;
    if DM.TBClientes.IsEmpty then
    raise Exception.Create('Cliente não encontrado.');

    DM.TBClientes.Edit;
    DM.TBClientesCLI_PASSWORD.Value:=SenhaMD5(Senha);
    DM.TBClientes.Post;

    //nao devolve o registro, para o hash da senha nao ir para o front.
    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg','Senha alterada com sucesso.');
    Result:=Retorno;

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(alterarsenha) exception: '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

//buscarfornecedor: como o "Buscar do Cadastro de Fornecedores" do Firenet. Confere se ja existe cliente com o mesmo
//NOME, CNPJ ou CPF e devolve os dados do fornecedor com os nomes dos campos do cliente (CLI_*). O Angus abre um
//cliente novo com esses dados, e a gravacao e pelo inserir.
function BuscarFornecedor(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var
  Retorno, Registro: TJSONObject;
  FOR_CODIGO: Integer;
  Cnpj, Cpf, Nome: String;
begin
  Registro:=nil;
  try
    FOR_CODIGO:=Req.ContentFields.Field('FOR_CODIGO').AsInteger;

    FormMain.Logar(PrefixLog+'(buscarfornecedor) fornecedor: '+FOR_CODIGO.ToString);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select FOR_BAIRRO as CLI_BAIRRO, FOR_CEP as CLI_CEP, FOR_CIDADE as CLI_CIDADE, FOR_CIDADECODIGO as CLI_CIDADECODIGO, '+
      'FOR_CNPJ as CLI_CNPJ, FOR_COMPLEMENTO as CLI_COMPLEMENTO, FOR_CPF as CLI_CPF, FOR_EMAIL as CLI_EMAIL, '+
      'FOR_ENDERECO as CLI_ENDERECO, FOR_ESTADO as CLI_ESTADO, FOR_ESTADOCODIGO as CLI_ESTADOCODIGO, FOR_FANTASIA as CLI_FANTASIA, '+
      'FOR_FONE1 as CLI_FONE1, FOR_FONE2 as CLI_FONE2, FOR_FONE3 as CLI_FONE3, FOR_IE as CLI_IE, FOR_NOME as CLI_NOME, '+
      'FOR_NUMERO as CLI_NUMERO, FOR_PAIS as CLI_PAIS, FOR_PAISCODIGO as CLI_PAISCODIGO, FOR_RG as CLI_RG, '+
      'FOR_TIPOPESSOA as CLI_TIPOPESSOA from FORNECEDORES where FOR_CODIGO=:codigo');
    DM.Query1.ParamByName('codigo').AsInteger:=FOR_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Fornecedor não encontrado.');

    Cnpj:=DM.Query1.FieldByName('CLI_CNPJ').AsString;
    Cpf :=DM.Query1.FieldByName('CLI_CPF').AsString;
    Nome:=DM.Query1.FieldByName('CLI_NOME').AsString;
    Registro:=DM.Query1.ToJSONObject;

    //verificar se ja existe (mesmo SQL do Firenet).
    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add('select count(*) as QTDE from CLIENTES where (CLI_CNPJ<>'''' and CLI_CNPJ=:cnpj) or (CLI_CPF<>'''' and CLI_CPF=:cpf) or CLI_NOME=:nome');
    DM.Query1.ParamByName('cnpj').AsString:=Cnpj;
    DM.Query1.ParamByName('cpf').AsString:=Cpf;
    DM.Query1.ParamByName('nome').AsString:=Nome;
    DM.Query1.Open;
    if DM.Query1.FieldByName('QTDE').AsInteger > 0 then
    raise Exception.Create('Já existe um cliente cadastrado com esses dados. (NOME ou CNPJ ou CPF)');
    DM.Query1.Close;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('msg',Registro);
    Result:=Retorno;

  except on ex:Exception do
    begin
      if Assigned(Registro) then FreeAndNil(Registro);
      FormMain.Logar(PrefixLog+'(buscarfornecedor) exception: '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

//MD5 da senha como o MD5Print(MD5String(...)) do Firenet: hexa minusculo, senha em ANSI (o MD5String recebe AnsiString).
function SenhaMD5(const Senha: String): String;
var MD5: THashMD5;
begin
  MD5:=THashMD5.Create;
  MD5.Update(TEncoding.ANSI.GetBytes(Senha));
  Result:=MD5.HashAsString;
end;

//registro do cliente para o front, sem o hash da senha (CLI_PASSWORD).
function ClienteJSON(DM: TDMFirenet): TJSONObject;
begin
  Result:=DM.TBClientes.ToJSONObject;
  Result.RemovePair('CLI_PASSWORD').Free;
end;

//###### RELATORIOS #######//rel01..rel13: os relatorios do ClientesRel do Firenet, na mesma ordem e com o mesmo SQL (PngBitBtn1Click).
function Relatorio(DM: TDMFirenet; Req: THorseRequest; Numero: Integer): TJSONObject;
const
  Meses: array[1..12] of String = ('Janeiro','Fevereiro','Março','Abril','Maio','Junho','Julho','Agosto','Setembro','Outubro','Novembro','Dezembro');
var Retorno, Usuario: TJSONObject;
  FormClientesFast: TFormClientesFast;
  QY: TFDQuery;
  TR: TFDTransaction;
  Rel: TfrxReport;
  DataInicial, DataFinal: TDate;
  CLI_STATUS, CLI_TIPOPESSOA, VEN_NOME, ATI_DESCRICAO, CID_NOME, MAI_DESCRICAO, LCA_DESCRICAO, VEN_NOME2, ESD_NOME, Titulo: String;
  CLI_VENDEDOR, CLI_ATIVIDADE, CID_CODIGO, CLI_MAILING, CLI_LOCAL, CLI_TELEVENDA, CLI_ESTADOCODIGO, Dias, Mes: Integer;

  //codigo vazio quando nao informado (no Firenet as variaveis recebiam o texto do Edit).
  function Cod(Valor: Integer): String;
  begin
    Result:=IfThen(Valor<>0,Valor.ToString,'');
  end;

  //filtros comuns: vendedor, status e tipo de pessoa sempre; os outros conforme o relatorio. P = alias da tabela CLIENTES.
  function Filtros(Atividade, Cidade, Mailing, Televenda, Estado: Boolean; const CampoLocal: String = ''; const P: String = ''): String;
  begin
    Result:='';
    if Atividade and (CLI_ATIVIDADE<>0)  then Result:=Result+' and '+P+'CLI_ATIVIDADE='+CLI_ATIVIDADE.ToString;
    if CLI_VENDEDOR<>0                   then Result:=Result+' and '+P+'CLI_VENDEDOR='+CLI_VENDEDOR.ToString;
    if Televenda and (CLI_TELEVENDA<>0)  then Result:=Result+' and '+P+'CLI_TELEVENDA='+CLI_TELEVENDA.ToString;
    if Mailing and (CLI_MAILING<>0)      then Result:=Result+' and '+P+'CLI_MAILING='+CLI_MAILING.ToString;
    if (CampoLocal<>'') and (CLI_LOCAL<>0) then Result:=Result+' and '+P+CampoLocal+'='+CLI_LOCAL.ToString;
    if Estado and (CLI_ESTADOCODIGO<>0)  then Result:=Result+' and '+P+'CLI_ESTADOCODIGO='+CLI_ESTADOCODIGO.ToString;
    if Cidade and (CID_NOME<>'')         then Result:=Result+' and '+P+'CLI_CIDADE='+QuotedStr(CID_NOME);
    if CLI_STATUS='ATIVOS'               then Result:=Result+' and '+P+'CLI_STATUS='+QuotedStr('A');
    if CLI_STATUS='INATIVOS'             then Result:=Result+' and '+P+'CLI_STATUS='+QuotedStr('I');
    if CLI_TIPOPESSOA='FISICA'           then Result:=Result+' and '+P+'CLI_TIPOPESSOA='+QuotedStr('F');
    if CLI_TIPOPESSOA='JURIDICA'         then Result:=Result+' and '+P+'CLI_TIPOPESSOA='+QuotedStr('J');
  end;

  procedure V(const Nome, Valor: String);
  begin
    Rel.Variables[Nome]:=QuotedStr(Valor);
  end;

  procedure Periodo;
  begin
    QY.ParamByName('datainicial').AsDate:=DataInicial;
    QY.ParamByName('datafinal').AsDate:=DataFinal;
  end;

begin
  Result:=nil;
  Retorno:=nil;
  Usuario:=nil;
  FormClientesFast:=nil;
  try
    {$REGION 'Variaveis'}
    DataInicial     :=Req.ContentFields.Field('datainicial').AsDate;
    DataFinal       :=Req.ContentFields.Field('datafinal').AsDate;
    CLI_STATUS      :=San(Req.ContentFields.Field('CLI_STATUS').AsString);
    CLI_TIPOPESSOA  :=San(Req.ContentFields.Field('CLI_TIPOPESSOA').AsString);
    CLI_VENDEDOR    :=Req.ContentFields.Field('CLI_VENDEDOR').AsInteger;
    VEN_NOME        :=San(Req.ContentFields.Field('VEN_NOME').AsString);
    CLI_ATIVIDADE   :=Req.ContentFields.Field('CLI_ATIVIDADE').AsInteger;
    ATI_DESCRICAO   :=San(Req.ContentFields.Field('ATI_DESCRICAO').AsString);
    CID_CODIGO      :=Req.ContentFields.Field('CID_CODIGO').AsInteger;
    CID_NOME        :=San(Req.ContentFields.Field('CID_NOME').AsString);
    CLI_MAILING     :=Req.ContentFields.Field('CLI_MAILING').AsInteger;
    MAI_DESCRICAO   :=San(Req.ContentFields.Field('MAI_DESCRICAO').AsString);
    CLI_LOCAL       :=Req.ContentFields.Field('CLI_LOCAL').AsInteger;
    LCA_DESCRICAO   :=San(Req.ContentFields.Field('LCA_DESCRICAO').AsString);
    CLI_TELEVENDA   :=Req.ContentFields.Field('CLI_TELEVENDA').AsInteger;
    VEN_NOME2       :=San(Req.ContentFields.Field('VEN_NOME2').AsString);
    CLI_ESTADOCODIGO:=Req.ContentFields.Field('CLI_ESTADOCODIGO').AsInteger;
    ESD_NOME        :=San(Req.ContentFields.Field('ESD_NOME').AsString);
    Dias            :=Req.ContentFields.Field('DIAS').AsInteger;
    Mes             :=Req.ContentFields.Field('MES').AsInteger;
    if (Numero=11) and ((Mes<1) or (Mes>12)) then raise Exception.Create('Informe o mês.');
    {$ENDREGION}

    FormMain.Logar(PrefixLog+'(rel'+Format('%.2d',[Numero])+')');

    Usuario:=GetUserFromToken(Req);

    DM.TBEmpresa.Close;
    DM.TBEmpresa.ParamByName('codigo').AsInteger:=1;
    DM.TBEmpresa.Open;

    FormClientesFast:=TFormClientesFast.Create(nil);
    try
      QY :=FormClientesFast.FindComponent('QY'+Format('%.2d',[Numero])) as TFDQuery;
      TR :=FormClientesFast.FindComponent('TR'+Format('%.2d',[Numero])) as TFDTransaction;
      Rel:=FormClientesFast.FindComponent('frxReport'+Numero.ToString) as TfrxReport;

      //conexao da requisicao (a do .dfm aponta para o DM de projeto, que pode ser de outra empresa).
      TR.Connection:=DM.FDConnection1;
      QY.Connection:=DM.FDConnection1;
      QY.Close;
      QY.SQL.Clear;

      case Numero of
        01: begin
              {$REGION 'Clientes por ramo de atividade'}
              Titulo:='Clientes por Ramo de Atividade';
              QY.SQL.Add(
                'select CLI_ATIVIDADE, CLI_CIDADE, CLI_CODIGO, CLI_ESTADO, CLI_FONE1, CLI_FONE2, CLI_NOME, '+
                'CLI_VENDEDOR, ATI_DESCRICAO, VEN_NOME from CLIENTES '+
                'left join ATIVIDADES on CLI_ATIVIDADE=ATI_CODIGO '+
                'left join VENDEDORES on CLI_VENDEDOR=VEN_CODIGO '+
                'where CLI_DTCADASTRO between :datainicial and :datafinal '+Filtros(True,True,False,False,False)+' order by ATI_DESCRICAO, CLI_NOME');
              Periodo;
              {$ENDREGION}
            end;
        02: begin
              {$REGION 'Clientes por cidade'}
              Titulo:='Clientes por Cidade';
              QY.SQL.Add(
                'select CLI_CODIGO, CLI_NOME, CLI_ENDERECO, CLI_NUMERO, CLI_BAIRRO, CLI_CIDADE, CLI_CIDADECODIGO, '+
                'CLI_CEP, CLI_FONE1, VEN_NOME from CLIENTES '+
                'left join VENDEDORES on CLI_VENDEDOR=VEN_CODIGO '+
                'where CLI_DTCADASTRO between :datainicial and :datafinal '+Filtros(False,True,False,False,False)+' order by CLI_CIDADE, CLI_NOME');
              Periodo;
              {$ENDREGION}
            end;
        03: begin
              {$REGION 'Clientes que nunca compraram'}
              Titulo:='Clientes que nunca compraram';
              QY.SQL.Add(
                'select CLI_NOME, CLI_CODIGO, CLI_EMAIL, CLI_FONE1, CLI_FONE2, CLI_FONE3, CLI_VENDEDOR, VEN_NOME from CLIENTES '+
                'left join VENDEDORES on CLI_VENDEDOR=VEN_CODIGO '+
                'where not exists (select first(1) VED_CLIENTE from VENDAS where VED_CLIENTE=CLI_CODIGO) '+Filtros(False,False,False,False,False)+' '+
                'order by VEN_NOME, CLI_NOME');
              {$ENDREGION}
            end;
        04: begin
              {$REGION 'Clientes sem compras em um periodo'}
              Titulo:='Clientes sem compras no período';
              QY.SQL.Add(
                'select A.VED_CLIENTE, C.CLI_FONE1, C.CLI_NOME, C.CLI_VENDEDOR, V.VEN_NOME, max(A.VED_DTEMISSAO) as ULTIMA, (current_date - max(A.VED_DTEMISSAO)) as DIAS, '+
                '(select first(1) B.VED_VALORTOTAL from VENDAS B where B.VED_CLIENTE=A.VED_CLIENTE order by B.VED_CODIGO desc) as VALOR '+
                'from VENDAS A '+
                'left join CLIENTES C on A.VED_CLIENTE=C.CLI_CODIGO '+
                'left join VENDEDORES V on C.CLI_VENDEDOR=V.VEN_CODIGO where 1=1'+Filtros(True,False,False,False,False,'','C.')+' '+
                'group by A.VED_CLIENTE, C.CLI_FONE1, C.CLI_NOME, C.CLI_VENDEDOR, V.VEN_NOME '+
                'having max(A.VED_DTEMISSAO) < :datainicial '+
                'order by V.VEN_NOME, C.CLI_NOME');
              QY.ParamByName('datainicial').AsDate:=DataInicial;
              {$ENDREGION}
            end;
        05: begin
              {$REGION 'Clientes por mailing'}
              Titulo:='Clientes por mailing';
              QY.SQL.Add(
                'select CLI_CODIGO, CLI_NOME, CLI_FONE1, CLI_FONE2, CLI_DTCADASTRO, CLI_MAILING, MAI_DESCRICAO, '+
                'A.VEN_NOME as VENDEDOR, B.VEN_NOME as TELEVENDA from CLIENTES '+
                'left join MAILINGS on CLI_MAILING=MAI_CODIGO '+
                'left join VENDEDORES A on CLI_VENDEDOR=A.VEN_CODIGO '+
                'left join VENDEDORES B on CLI_TELEVENDA=B.VEN_CODIGO '+
                'where CLI_DTCADASTRO between :datainicial and :datafinal '+Filtros(False,False,True,True,False)+' '+
                'order by MAI_DESCRICAO, CLI_NOME');
              Periodo;
              {$ENDREGION}
            end;
        06: begin
              {$REGION 'Clientes por local de trabalho'}
              Titulo:='Clientes por local de trabalho';
              QY.SQL.Add(
                'select CLI_CIDADE, CLI_CODIGO, CLI_ESTADO, CLI_NOME, CLI_FONE1, CLI_FONE2, CLI_DTCADASTRO, CLI_LOCALTRABALHO, LCA_DESCRICAO, '+
                'A.VEN_NOME as VENDEDOR, B.VEN_NOME as TELEVENDA from CLIENTES '+
                'left join LOCAIS on CLI_LOCALTRABALHO=LCA_CODIGO '+
                'left join VENDEDORES A on CLI_VENDEDOR=A.VEN_CODIGO '+
                'left join VENDEDORES B on CLI_TELEVENDA=B.VEN_CODIGO '+
                'where CLI_DTCADASTRO between :datainicial and :datafinal '+Filtros(False,False,False,True,True,'CLI_LOCALTRABALHO')+' '+
                'order by LCA_DESCRICAO, CLI_NOME');
              Periodo;
              {$ENDREGION}
            end;
        07: begin
              {$REGION 'Clientes por local de estudo'}
              Titulo:='Clientes por local de estudo';
              QY.SQL.Add(
                'select CLI_CODIGO, CLI_NOME, CLI_FONE1, CLI_FONE2, CLI_DTCADASTRO, CLI_LOCALESTUDA, LCA_DESCRICAO, '+
                'A.VEN_NOME as VENDEDOR, B.VEN_NOME as TELEVENDA from CLIENTES '+
                'left join LOCAIS on CLI_LOCALESTUDA=LCA_CODIGO '+
                'left join VENDEDORES A on CLI_VENDEDOR=A.VEN_CODIGO '+
                'left join VENDEDORES B on CLI_TELEVENDA=B.VEN_CODIGO '+
                'where CLI_DTCADASTRO between :datainicial and :datafinal '+Filtros(False,False,False,True,False,'CLI_LOCALESTUDA')+' '+
                'order by LCA_DESCRICAO, CLI_NOME');
              Periodo;
              {$ENDREGION}
            end;
        08: begin
              {$REGION 'Clientes por estado'}
              Titulo:='Clientes por estado';
              QY.SQL.Add(
                'select CLI_CODIGO, CLI_NOME, CLI_FONE1, CLI_FONE2, CLI_DTCADASTRO, CLI_ESTADOCODIGO, ESD_NOME, '+
                'A.VEN_NOME as VENDEDOR, B.VEN_NOME as TELEVENDA from CLIENTES '+
                'left join ESTADOS on CLI_ESTADOCODIGO=ESD_CODIGO '+
                'left join VENDEDORES A on CLI_VENDEDOR=A.VEN_CODIGO '+
                'left join VENDEDORES B on CLI_TELEVENDA=B.VEN_CODIGO '+
                'where CLI_DTCADASTRO between :datainicial and :datafinal '+Filtros(True,False,False,True,True)+' '+
                'order by ESD_NOME, CLI_NOME');
              Periodo;
              {$ENDREGION}
            end;
        09: begin
              {$REGION 'Clientes devedores acima do limite de credito'}
              Titulo:='Clientes devedores acima do limite de crédito';
              QY.SQL.Add(
                'select REE_CLIENTE, CLI_FONE1, CLI_LIMITECREDITO, CLI_NOME, CLI_VENDEDOR, '+
                'VEN_NOME, sum(REE_VALOR+REE_VALORACESSORIAS) as TOTAL from RECEBER '+
                'left join CLIENTES on REE_CLIENTE=CLI_CODIGO '+
                'left join VENDEDORES on CLI_VENDEDOR=VEN_CODIGO '+
                'where REE_STATUS=''A'' '+Filtros(False,False,False,False,False)+' '+
                'group by CLI_VENDEDOR, VEN_NOME, REE_CLIENTE, CLI_FONE1, CLI_NOME, CLI_LIMITECREDITO '+
                'having sum(REE_VALOR+REE_VALORACESSORIAS) > CLI_LIMITECREDITO '+
                'order by VEN_NOME, CLI_NOME');
              {$ENDREGION}
            end;
        10: begin
              {$REGION 'Clientes devedores a mais de x dias'}
              Titulo:='Clientes devedores a mais de x dias';
              QY.SQL.Add(
                'select A.REE_CLIENTE, C.CLI_BLOQUEARVENDA, C.CLI_DIACOBRANCA, C.CLI_LIMITECREDITO, '+
                'C.CLI_MENSALISTA, C.CLI_NOME, C.CLI_VENDEDOR, V.VEN_NOME, '+
                '(select first(1) B.REE_DTVENCIMENTO from RECEBER B where B.REE_CLIENTE=A.REE_CLIENTE and B.REE_STATUS=''A'' order by B.REE_DTVENCIMENTO) as VECTOMAISANTIGO, '+
                '(select sum(iif(D.REE_DTVENCIMENTO < :data, D.REE_VALOR, 0)) as VEN from RECEBER D where D.REE_CLIENTE=A.REE_CLIENTE and D.REE_STATUS=''A'') as VENCIDOS, '+
                '(select sum(iif(E.REE_DTVENCIMENTO >= current_date, E.REE_VALOR, 0)) as VEN from RECEBER E where E.REE_CLIENTE=A.REE_CLIENTE and E.REE_STATUS=''A'') as AVENCER '+
                'from RECEBER A '+
                'left join CLIENTES C on A.REE_CLIENTE=C.CLI_CODIGO '+
                'left join VENDEDORES V on C.CLI_VENDEDOR=V.VEN_CODIGO '+
                'where A.REE_DTVENCIMENTO < :data and A.REE_STATUS=''A'' '+Filtros(False,False,False,False,False)+' '+
                'group by A.REE_CLIENTE, C.CLI_NOME, C.CLI_BLOQUEARVENDA, C.CLI_MENSALISTA, '+
                'C.CLI_DIACOBRANCA, C.CLI_LIMITECREDITO, C.CLI_VENDEDOR, V.VEN_NOME '+
                'order by V.VEN_NOME, C.CLI_NOME');
              QY.ParamByName('data').AsDate:=Date-Dias;
              {$ENDREGION}
            end;
        11: begin
              {$REGION 'Clientes aniversariantes por vendedor'}
              Titulo:='Clientes aniversariantes por vendedor.';
              QY.SQL.Add(
                'select CLI_CIDADE, CLI_CODIGO, CLI_DTNASC, CLI_ESTADO, CLI_FONE1, CLI_FONE2, '+
                'CLI_FONE3, CLI_NOME, CLI_STATUS, CLI_VENDEDOR, VEN_NOME from CLIENTES '+
                'left join VENDEDORES on CLI_VENDEDOR=VEN_CODIGO '+
                'where extract(MONTH from CLI_DTNASC)=:mes '+
                'and CLI_DTCADASTRO between :datainicial and :datafinal '+Filtros(True,True,False,False,False)+' order by VEN_NOME, CLI_NOME');
              Periodo;
              QY.ParamByName('mes').AsInteger:=Mes;
              {$ENDREGION}
            end;
        12: begin
              {$REGION 'Classificacao dos clientes'}
              Titulo:='Classificação dos clientes.';
              QY.SQL.Add(
                'select CLI_CODIGO, CLI_EMAIL, CLI_FONE1, CLI_FONE2, CLI_NOME, CLI_VENDEDOR, VEN_NOME, ULTIMAVENDA, datediff(day, x.ULTIMAVENDA, current_date) as DIAS, '+
                'case '+
                '  when datediff(day, x.ULTIMAVENDA, current_date) between 1   and 60  then ''01 - ATIVOS'' '+
                '  when datediff(day, x.ULTIMAVENDA, current_date) between 61  and 120 then ''02 - QUASE INATIVOS'' '+
                '  when datediff(day, x.ULTIMAVENDA, current_date) between 121 and 180 then ''03 - INATIVOS RECENTE'' '+
                '  when datediff(day, x.ULTIMAVENDA, current_date) between 181 and 360 then ''04 - INATIVOS'' '+
                '  when datediff(day, x.ULTIMAVENDA, current_date) > 360 then ''05 - EX-CLIENTES'' '+
                '  when x.ULTIMAVENDA is null then ''06 - NUNCA COMPRARAM'' '+
                'end as CLASSIFICACAO '+
                'from '+
                '  (select CLI_CODIGO, CLI_EMAIL, CLI_FONE1, CLI_FONE2, CLI_NOME, CLI_VENDEDOR, VEN_NOME, '+
                '    (select first(1) VED_DTEMISSAO from VENDAS where VED_CLIENTE=CLI_CODIGO and VED_STATUS=''F'' and VED_ENTRADASAIDA=''S'' '+
                '     order by VED_CODIGO desc) as ULTIMAVENDA '+
                '   from CLIENTES '+
                '   left join VENDEDORES on CLI_VENDEDOR=VEN_CODIGO '+
                '   where 1=1 '+Filtros(False,False,False,False,False)+' ) x '+
                'order by 6,10,5');
              {$ENDREGION}
            end;
        13: begin
              {$REGION 'Clientes com reposicoes'}
              Titulo:='Clientes com reposições.';
              QY.SQL.Add(
                'select CLI_CODIGO, CLI_FONE1, CLI_FONE2, CLI_FONE3, CLI_NOME, CLI_REPOSICOES, CLI_VENDEDOR, VEN_NOME from CLIENTES '+
                'left join VENDEDORES on CLI_VENDEDOR=VEN_CODIGO '+
                'where CLI_REPOSICOES>0 '+Filtros(False,False,False,False,False)+' '+
                'order by VEN_NOME, CLI_NOME');
              {$ENDREGION}
            end;
      end;
      QY.Open;

      {$REGION 'Variaveis report'}
      V('TITULO', Titulo);
      CarregarLogoSVGFast(DM,Rel);
      V('USUARIO',Usuario.GetValue<String>('USU_APELIDO'));
      V('HEADER1',DM.TBEmpresaEMP_NOME.Value);
      V('HEADER2',DM.TBEmpresaEMP_FONE1.Value+' - '+DM.TBEmpresaEMP_EMAIL.Value);
      V('HEADER3',DM.TBEmpresaEMP_CNPJ.Value);
      V('CLI_TIPOPESSOA',CLI_TIPOPESSOA);
      V('VEN_CODIGO',Cod(CLI_VENDEDOR));
      V('VEN_NOME',VEN_NOME);
      //os relatorios 2, 3, 4 e 13 usam STATUS; os outros, CLI_STATUS (como no Firenet).
      if Numero in [2,3,4,13] then V('STATUS',CLI_STATUS) else V('CLI_STATUS',CLI_STATUS);
      if Numero in [1,2,5,6,7,8,11] then
      begin
        V('DATAINICIAL',DateToStr(DataInicial));
        V('DATAFINAL',DateToStr(DataFinal));
      end;
      if Numero in [1,4,8,11] then
      begin
        V('ATI_CODIGO',Cod(CLI_ATIVIDADE));
        V('ATI_DESCRICAO',ATI_DESCRICAO);
      end;
      if Numero in [1,11] then
      begin
        V('CID_CODIGO',Cod(CID_CODIGO));
        V('CID_NOME',CID_NOME);
      end;
      if Numero=2 then
      begin
        V('CLI_CIDADE',CID_NOME);
        V('CLI_CIDADECODIGO',Cod(CID_CODIGO));
      end;
      if Numero in [5,6,7,8] then
      begin
        V('VEN_CODIGO2',Cod(CLI_TELEVENDA)); //televenda.
        V('VEN_NOME2',VEN_NOME2);
      end;
      if Numero=5 then
      begin
        V('MAI_CODIGO',Cod(CLI_MAILING));
        V('MAI_DESCRICAO',MAI_DESCRICAO);
      end;
      if Numero in [6,7] then
      begin
        V('LCA_CODIGO',Cod(CLI_LOCAL));
        V('LCA_DESCRICAO',LCA_DESCRICAO);
      end;
      if Numero=6 then
      begin
        V('ESD_SIGLA',Cod(CLI_ESTADOCODIGO));
        V('ESD_NOME',ESD_NOME);
      end;
      if Numero=8 then
      begin
        V('ESD_CODIGO',Cod(CLI_ESTADOCODIGO));
        V('ESD_NOME',ESD_NOME);
      end;
      if Numero=10 then V('DIAS',Dias.ToString+' ('+DateToStr(Date-Dias)+')');
      if Numero=11 then V('MES',Meses[Mes]);
      {$ENDREGION}

      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','N');
      Retorno.AddPair('msg',ExportarRelatorioBase64(Rel,FormClientesFast.frxPDFExport1));
      Result:=Retorno;
    finally
      FreeAndNil(FormClientesFast);
      if Assigned(Usuario) then FreeAndNil(Usuario);
    end;

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(rel'+Format('%.2d',[Numero])+') exception: '+ex.Message);
      Retorno:=TJSONObject.Create;
      Retorno.AddPair('erro','S');
      Retorno.AddPair('token','valido');
      Retorno.AddPair('msg',ex.Message);
      Result:=Retorno;
    end;
  end;
end;

end.
