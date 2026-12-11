//Atualizacoes:
//2026.12.07 - Criada: cartas de correcao da NF-e (FormNfeCCe do Firenet, tabela NFECCE): incluir, alterar, excluir, enviar para a
//             SEFAZ (EnviaCCe2G), imprimir (NfeCCeFast) e os dados do e-mail com o PDF e o XML (GerarEmail do FormNfeCCe).
unit Firenet.NfeCCe;

//##############################################################################
// A TBNfeCce do DM nao tem os eventos do Firenet; as regras deles ficam aqui://
// - AfterInsert: data/hora, sequencial (o maior + 1) e o limite de 20       //
//   cartas por NF-e;                                                         //
// - AfterEdit/BeforeDelete: carta protocolada nao e alterada nem excluida;   //
// - BeforePost, AfterPost e AfterDelete: auditoria e o NFE_TOTALCCE (o maior //
//   sequencial da nota).                                                     //
// A carta so e feita em NF-e finalizada (nem em aberto, nem cancelada, nem   //
// inutilizada), como no CartasDeCorrecao1Click do FormNfe.                   //
// O XML fica em <chave>-procCCe.xml na pasta da NF-e (PastaNfe); cada envio  //
// grava por cima do anterior, como no Firenet.                               //
// O e-mail sai pela tela de envio do Angus (firenet/emails): a op email so   //
// devolve os dados preenchidos (conta do vendedor, assunto do                //
// PAR_NFECCEEMAILASSUNTO com as variaveis trocadas e os destinatarios), o    //
// PDF e o XML.                                                               //
//##############################################################################

interface

uses Horse, System.JSON, System.SysUtils, DataSet.Serialize, Main, DataModFirenet;

procedure RegistrarRotas;
procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Enviar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function Imprimir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Email(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;

const
  PrefixLog='FIRENET.NFECCE: ';
  LimiteCartas=20;

implementation
uses System.Classes, System.IOUtils, Data.DB, Acessos, Funcoes, NFe_Util_2G_TLB, NfeComum, NfeCCeFast;

//auxiliares, no fim da unit.
function RetornoOK(Msg: TJSONValue): TJSONObject; forward;
function RetornoErro(const Msg: String): TJSONObject; forward;
function ApelidoUsuario(Req: THorseRequest): String; forward;
procedure SalvarArquivo(const FileName, Conteudo: String); forward;
function LerTexto(Req: THorseRequest): String; forward;
procedure AbrirNfe(DM: TDMFirenet; NFE_CODIGO: Integer); forward;
procedure ConferirNfe(DM: TDMFirenet); forward;
procedure AbrirCartas(DM: TDMFirenet; NFE_CODIGO: Integer); forward;
procedure AbrirCarta(DM: TDMFirenet; NCC_CODIGO: Integer); forward;
function MaiorSequencial(DM: TDMFirenet; NFE_CODIGO: Integer): Integer; forward;
procedure AtualizarTotalNfe(DM: TDMFirenet; NFE_CODIGO: Integer); forward;
function PDFCCe(DM: TDMFirenet; NFE_CODIGO: Integer): String; forward;
procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/nfecce', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livre: listar (as cartas da NF-e).
  RegistrarFuncao('firenet/nfecce','inserir',  'NF-e - Cartas de Correção','Incluir');
  RegistrarFuncao('firenet/nfecce','atualizar','NF-e - Cartas de Correção','Editar');
  RegistrarFuncao('firenet/nfecce','excluir',  'NF-e - Cartas de Correção','Excluir');
  RegistrarFuncao('firenet/nfecce','enviar',   'NF-e - Cartas de Correção','Enviar para a SEFAZ');
  RegistrarFuncao('firenet/nfecce','imprimir', 'NF-e - Cartas de Correção','Imprimir');
  RegistrarFuncao('firenet/nfecce','email',    'NF-e - Cartas de Correção','Enviar por e-mail');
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

      if Operacao='listar'    then Res.Send( Listar(DM,Req)          ).Status(200) else
      if Operacao='inserir'   then Res.Send( Inserir(DM,Req)         ).Status(200) else
      if Operacao='atualizar' then Res.Send( Atualizar(DM,Req)       ).Status(200) else
      if Operacao='excluir'   then Res.Send( Excluir(DM,Req)         ).Status(200) else
      if Operacao='enviar'    then Res.Send( Enviar(DM,Req,Empresa)  ).Status(200) else
      if Operacao='imprimir'  then Res.Send( Imprimir(DM,Req)        ).Status(200) else
      if Operacao='email'     then Res.Send( Email(DM,Req,Empresa)   ).Status(200) else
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

//###### OPERACOES #######

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op listar: NFE_CODIGO. As cartas da nota, a ultima primeiro (ordem da TBNfeCce).
var
  NFE_CODIGO: Integer;
  Retorno: TJSONObject;
begin
  try
    NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(listar) '+NFE_CODIGO.ToString);
    AbrirCartas(DM,NFE_CODIGO);
    DM.TBNfeCce.FetchAll;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('contador',DM.TBNfeCce.RecordCount);
    Retorno.AddPair('msg',DM.TBNfeCce.ToJSONArray);
    Result:=Retorno;

  except on ex:Exception do
    Result:=RetornoErro(ex.Message);
  end;
end;

function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op inserir: NCC_NFE e NCC_TEXTO. AfterInsert/BeforePost/AfterPost da TBNfeCce do Firenet.
var
  NCC_NFE, Sequencial: Integer;
  Texto, Apelido: String;
begin
  try
    NCC_NFE:=SoNumeros(Req.ContentFields.Field('NCC_NFE').AsString);
    Texto:=LerTexto(Req);
    Apelido:=ApelidoUsuario(Req);
    FormMain.Logar(PrefixLog+'(inserir) NFe '+NCC_NFE.ToString+' por '+Apelido);

    AbrirNfe(DM,NCC_NFE);
    ConferirNfe(DM);
    Sequencial:=MaiorSequencial(DM,NCC_NFE);
    if Sequencial>=LimiteCartas then
    raise Exception.Create('Não é possível realizar mais do que '+IntToStr(LimiteCartas)+' cartas de correção para uma NFe.');

    AbrirCartas(DM,NCC_NFE);
    DM.TBNfeCce.Insert;
    DM.TBNfeCceNCC_DATA.Value:=Date;
    DM.TBNfeCceNCC_HORA.Value:=Time;
    DM.TBNfeCceNCC_DTCADASTRO.Value:=Date;
    DM.TBNfeCceNCC_HRCADASTRO.Value:=Time;
    DM.TBNfeCceNCC_DTATUALIZACAO.Value:=Date;
    DM.TBNfeCceNCC_HRATUALIZACAO.Value:=Time;
    DM.TBNfeCceNCC_USUARIO.Value:=Apelido;
    DM.TBNfeCceNCC_NFE.Value:=NCC_NFE;
    DM.TBNfeCceNCC_SEQUENCIAL.Value:=Sequencial+1;
    DM.TBNfeCceNCC_TEXTO.Value:=Texto;
    DM.TBNfeCceNCC_PROTOCOLO.Value:='';
    DM.TBNfeCceNCC_PROTOCOLODH.Value:='';
    DM.TBNfeCce.Post;

    AtualizarTotalNfe(DM,NCC_NFE);
    Result:=RetornoOK(DM.TBNfeCce.ToJSONObject);

  except on ex:Exception do
    begin
      if DM.TBNfeCce.State in [dsEdit,dsInsert] then DM.TBNfeCce.Cancel;
      FormMain.Logar(PrefixLog+'(inserir) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op atualizar: NCC_CODIGO e NCC_TEXTO. So a carta ainda nao protocolada (AfterEdit da TBNfeCce do Firenet).
var
  Texto, Apelido: String;
begin
  try
    Texto:=LerTexto(Req);
    Apelido:=ApelidoUsuario(Req);
    AbrirCarta(DM,SoNumeros(Req.ContentFields.Field('NCC_CODIGO').AsString));
    FormMain.Logar(PrefixLog+'(atualizar) '+DM.TBNfeCceNCC_CODIGO.AsString+' por '+Apelido);
    ConferirNfe(DM);
    if Trim(DM.TBNfeCceNCC_PROTOCOLO.Value)<>'' then
    raise Exception.Create('Não é possível alterar uma CCe já protocolada.');

    DM.TBNfeCce.Edit;
    DM.TBNfeCceNCC_TEXTO.Value:=Texto;
    DM.TBNfeCceNCC_DTATUALIZACAO.Value:=Date;
    DM.TBNfeCceNCC_HRATUALIZACAO.Value:=Time;
    DM.TBNfeCceNCC_USUARIO.Value:=Apelido;
    DM.TBNfeCce.Post;

    Result:=RetornoOK(DM.TBNfeCce.ToJSONObject);

  except on ex:Exception do
    begin
      if DM.TBNfeCce.State in [dsEdit,dsInsert] then DM.TBNfeCce.Cancel;
      FormMain.Logar(PrefixLog+'(atualizar) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op excluir: NCC_CODIGO. So a carta ainda nao protocolada (BeforeDelete/AfterDelete da TBNfeCce do Firenet).
var NFE_CODIGO: Integer;
begin
  try
    AbrirCarta(DM,SoNumeros(Req.ContentFields.Field('NCC_CODIGO').AsString));
    FormMain.Logar(PrefixLog+'(excluir) '+DM.TBNfeCceNCC_CODIGO.AsString+' por '+ApelidoUsuario(Req));
    if Trim(DM.TBNfeCceNCC_PROTOCOLO.Value)<>'' then
    raise Exception.Create('Não é possível eliminar uma CCe já protocolada.');
    NFE_CODIGO:=DM.TBNfeCceNCC_NFE.Value;
    DM.TBNfeCce.Delete;
    AtualizarTotalNfe(DM,NFE_CODIGO);
    Result:=RetornoOK(TJSONString.Create('Carta de correção eliminada.'));

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(excluir) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Enviar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op enviar: NCC_CODIGO. EnviarCCe1Click do FormNfeCCe: evento da carta de correcao na SEFAZ (EnviaCCe2G); com o cStat 135, grava o
//<chave>-procCCe.xml, o protocolo e a data/hora. Devolve {CSTAT, MOTIVO, PROTOCOLO, PROTOCOLODH, CCE}.
var
  U: NFe_Util_2G_Interface;
  ProcCCe, MsgDados, MsgRetWS, MsgResultado, NroProtocolo, DhProtocolo: WideString;
  cStat: Integer;
  Apelido, Pasta, Chave, Certificado, DataCorrecao: String;
  Retorno: TJSONObject;
begin
  try
    Apelido:=ApelidoUsuario(Req);
    AbrirCarta(DM,SoNumeros(Req.ContentFields.Field('NCC_CODIGO').AsString));
    FormMain.Logar(PrefixLog+'(enviar) '+DM.TBNfeCceNCC_CODIGO.AsString+' por '+Apelido);
    ConferirNfe(DM);
    if Trim(DM.TBNfeCceNCC_PROTOCOLO.Value)<>'' then
    raise Exception.Create('Esta carta de correção já foi protocolada.');
    Chave:=Trim(DM.TBNfeNFE_CHAVEACESSO.Value);
    if Chave='' then
    raise Exception.Create('Esta NFe não tem chave de acesso.');

    Pasta:=PastaNfe(Empresa,DM.TBNfeNFE_DTEMISSAO.Value);
    if not ForceDirectories(Pasta) then
    raise Exception.Create('Não foi possível criar a pasta dos XMLs da NFe no servidor.');
    Certificado:=NomeCertificadoFlexDocs(DM);
    //data e hora da carta com o fuso dos parametros (DateToFBDate + TimeToStr + PAR_FUSOHORARIO do Firenet).
    DataCorrecao:=FormatDateTime('yyyy"-"mm"-"dd',DM.TBNfeCceNCC_DATA.Value)+'T'+FormatDateTime('hh":"nn":"ss',DM.TBNfeCceNCC_HORA.Value)+
                  DM.TBParametrosPAR_FUSOHORARIO.Value;

    MsgDados:='';
    MsgRetWS:='';
    MsgResultado:='';
    NroProtocolo:='';
    DhProtocolo:='';
    cStat:=0;
    IniciarCOM;
    try
      U:=CoUtil.Create;
      try
        ProcCCe:=U.EnviaCCe2G(DM.TBParametrosPAR_SIGLAWS.Value,
                              StrToInt(DM.TBParametrosPAR_TIPOAMBIENTE.Value),
                              Certificado,
                              '4.00', //como no Firenet.
                              MsgDados,
                              MsgRetWS,
                              cStat,
                              MsgResultado,
                              Chave,
                              DM.TBNfeCceNCC_TEXTO.Value,
                              0, //texto acentuado - 0:nao 1:sim.
                              DM.TBNfeCceNCC_SEQUENCIAL.Value,
                              DataCorrecao,
                              NroProtocolo,
                              DhProtocolo,
                              ProxyNFe(DM),
                              DM.TBParametrosPAR_PROXYUSER.Value,
                              DM.TBParametrosPAR_PROXYPASSWORD.Value,
                              DM.TBParametrosPAR_LICENCADLL.Value);
      finally
        U:=nil;
      end;
    finally
      FinalizarCOM;
    end;
    FormMain.Logar(PrefixLog+'(enviar) '+DM.TBNfeCceNCC_CODIGO.AsString+' retorno '+cStat.ToString+' - '+String(MsgResultado));
    if cStat<>135 then
    raise Exception.Create('O envio da carta de correção falhou.'+#13#10#13#10+String(MsgResultado));

    if ProcCCe<>'' then
    SalvarArquivo(Pasta+Chave+'-procCCe.xml',ProcCCe);

    DM.TBNfeCce.Edit;
    DM.TBNfeCceNCC_PROTOCOLO.Value:=NroProtocolo;
    DM.TBNfeCceNCC_PROTOCOLODH.Value:=DhProtocolo;
    DM.TBNfeCceNCC_DTATUALIZACAO.Value:=Date;
    DM.TBNfeCceNCC_HRATUALIZACAO.Value:=Time;
    DM.TBNfeCceNCC_USUARIO.Value:=Apelido;
    DM.TBNfeCce.Post;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('CSTAT',TJSONNumber.Create(cStat));
    Retorno.AddPair('MOTIVO',String(MsgResultado));
    Retorno.AddPair('PROTOCOLO',String(NroProtocolo));
    Retorno.AddPair('PROTOCOLODH',String(DhProtocolo));
    Retorno.AddPair('CCE',DM.TBNfeCce.ToJSONObject);
    Result:=RetornoOK(Retorno);

  except on ex:Exception do
    begin
      if DM.TBNfeCce.State in [dsEdit,dsInsert] then DM.TBNfeCce.Cancel;
      FormMain.Logar(PrefixLog+'(enviar) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Imprimir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op imprimir: NFE_CODIGO. Imprimir1Click do FormNfeCCe: as cartas protocoladas da nota em PDF (base64).
var NFE_CODIGO: Integer;
begin
  try
    NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(imprimir) '+NFE_CODIGO.ToString);
    Result:=RetornoOK(TJSONString.Create(PDFCCe(DM,NFE_CODIGO)));

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(imprimir) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Email(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op email: NCC_CODIGO. GerarEmail do FormNfeCCe: devolve {EMAIL (campos da tela de envio ja preenchidos), PDF, XML, NOMEPDF, NOMEXML}.
//Conta = a do vendedor da nota (VEN_EMAILCONTA); assunto = PAR_NFECCEEMAILASSUNTO, com |NFE_CODIGO|, |NFE_CHAVEACESSO|, |NFE_NOME|,
//|NCC_PROTOCOLO|, |NCC_PROTOCOLODH| e |EMP_NOME| trocados; destinatarios = CLI_EMAIL, CLI_EMAIL2 e, com PAR_NFEEMAILTRANSP=S, o e-mail
//da transportadora. O envio e pela op enviar de firenet/emails.
var
  Chave, ArquivoXML, PDF, XML, Destinatarios, Mensagem: String;
  NFE_CODIGO, Conta, Assunto: Integer;
  Dados, Retorno: TJSONObject;

  procedure Juntar(const Email: String);
  begin
    if Trim(Email)='' then Exit;
    if Destinatarios<>'' then Destinatarios:=Destinatarios+',';
    Destinatarios:=Destinatarios+Trim(Email);
  end;

begin
  try
    AbrirCarta(DM,SoNumeros(Req.ContentFields.Field('NCC_CODIGO').AsString));
    FormMain.Logar(PrefixLog+'(email) '+DM.TBNfeCceNCC_CODIGO.AsString);
    if Trim(DM.TBNfeCceNCC_PROTOCOLO.Value)='' then
    raise Exception.Create('Esta carta de correção ainda não foi protocolada.');
    Chave:=Trim(DM.TBNfeNFE_CHAVEACESSO.Value);
    NFE_CODIGO:=DM.TBNfeNFE_CODIGO.Value;
    ArquivoXML:=PastaNfe(Empresa,DM.TBNfeNFE_DTEMISSAO.Value)+Chave+'-procCCe.xml';
    if (Chave='') or not TFile.Exists(ArquivoXML) then
    raise Exception.Create('Arquivo XML da carta de correção não encontrado no servidor.');

    Dados:=TJSONObject.Create;
    try
      //cliente e destinatarios.
      Destinatarios:='';
      DM.Query1.Close;
      DM.Query1.SQL.Text:='select CLI_NOME, CLI_EMAIL, CLI_EMAIL2 from CLIENTES where CLI_CODIGO=:cliente';
      DM.Query1.ParamByName('cliente').AsInteger:=DM.TBNfeNFE_CLIENTE.Value;
      DM.Query1.Open;
      Dados.AddPair('EMA_CLIENTE',DM.TBNfeNFE_CLIENTE.AsString);
      Dados.AddPair('CLI_NOME',DM.Query1.FieldByName('CLI_NOME').AsString);
      Juntar(DM.Query1.FieldByName('CLI_EMAIL').AsString);
      Juntar(DM.Query1.FieldByName('CLI_EMAIL2').AsString);
      if DM.TBParametrosPAR_NFEEMAILTRANSP.Value='S' then Juntar(DM.TBNfeNFE_TRANSPEMAIL.Value);
      Dados.AddPair('EMA_DESTINATARIOS',Destinatarios);

      //vendedor da nota e a conta de e-mail dele.
      Conta:=0;
      DM.Query1.Close;
      DM.Query1.SQL.Text:='select VEN_NOME, VEN_EMAILCONTA from VENDEDORES where VEN_CODIGO=:vendedor';
      DM.Query1.ParamByName('vendedor').AsInteger:=DM.TBNfeNFE_VENDEDOR.Value;
      DM.Query1.Open;
      if not DM.Query1.IsEmpty then
      begin
        Dados.AddPair('EMA_VENDEDOR',DM.TBNfeNFE_VENDEDOR.AsString);
        Dados.AddPair('VEN_NOME',DM.Query1.FieldByName('VEN_NOME').AsString);
        Conta:=DM.Query1.FieldByName('VEN_EMAILCONTA').AsInteger;
      end;
      if Conta<>0 then
      begin
        DM.Query1.Close;
        DM.Query1.SQL.Text:='select EMC_CODIGO, EMC_NOME, EMC_ASSINATURA, EMC_CONFIRMACAO from EMAILSCONTAS where EMC_CODIGO=:conta';
        DM.Query1.ParamByName('conta').AsInteger:=Conta;
        DM.Query1.Open;
        if not DM.Query1.IsEmpty then
        begin
          Dados.AddPair('EMA_EMAILCONTA',DM.Query1.FieldByName('EMC_CODIGO').AsString);
          Dados.AddPair('EMC_NOME',DM.Query1.FieldByName('EMC_NOME').AsString);
          Dados.AddPair('EMA_ASSINATURA',DM.Query1.FieldByName('EMC_ASSINATURA').AsString);
          Dados.AddPair('EMA_CONFIRMACAO',DM.Query1.FieldByName('EMC_CONFIRMACAO').AsString);
        end;
      end;

      //assunto padrao da CC-e, com as variaveis trocadas.
      Assunto:=DM.TBParametrosPAR_NFECCEEMAILASSUNTO.Value;
      if Assunto<>0 then
      begin
        DM.Query1.Close;
        DM.Query1.SQL.Text:='select ASS_CODIGO, ASS_DESCRICAO, ASS_TEXTO, ASS_HTML from ASSUNTOS where ASS_CODIGO=:assunto';
        DM.Query1.ParamByName('assunto').AsInteger:=Assunto;
        DM.Query1.Open;
        if not DM.Query1.IsEmpty then
        begin
          Mensagem:=DM.Query1.FieldByName('ASS_TEXTO').AsString;
          Mensagem:=StringReplace(Mensagem,'|NFE_CODIGO|',IntToStr(NFE_CODIGO),[rfReplaceAll]);
          Mensagem:=StringReplace(Mensagem,'|NFE_CHAVEACESSO|',Chave,[rfReplaceAll]);
          Mensagem:=StringReplace(Mensagem,'|NFE_NOME|',DM.TBNfeNFE_NOME.Value,[rfReplaceAll]);
          Mensagem:=StringReplace(Mensagem,'|NCC_PROTOCOLO|',DM.TBNfeCceNCC_PROTOCOLO.Value,[rfReplaceAll]);
          Mensagem:=StringReplace(Mensagem,'|NCC_PROTOCOLODH|',DM.TBNfeCceNCC_PROTOCOLODH.Value,[rfReplaceAll]);
          Mensagem:=StringReplace(Mensagem,'|EMP_NOME|',DM.TBEmpresaEMP_NOME.Value,[rfReplaceAll]);
          Dados.AddPair('EMA_ASSUNTO',DM.Query1.FieldByName('ASS_CODIGO').AsString);
          Dados.AddPair('ASS_DESCRICAO',DM.Query1.FieldByName('ASS_DESCRICAO').AsString);
          Dados.AddPair('EMA_MENSAGEM',Mensagem);
          Dados.AddPair('EMA_HTML',DM.Query1.FieldByName('ASS_HTML').AsString);
        end;
      end;
      DM.Query1.Close;

      PDF:=PDFCCe(DM,NFE_CODIGO);
      XML:=FileToBase64(ArquivoXML);

      Retorno:=TJSONObject.Create;
      Retorno.AddPair('EMAIL',Dados);
      Dados:=nil; //passou para o Retorno.
      Retorno.AddPair('PDF',PDF);
      Retorno.AddPair('XML',XML);
      Retorno.AddPair('NOMEPDF',Chave+'-procCCe.pdf');
      Retorno.AddPair('NOMEXML',Chave+'-procCCe.xml');
      Result:=RetornoOK(Retorno);
    finally
      Dados.Free;
    end;

  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(email) exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

//###### AUXILIARES #######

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

function ApelidoUsuario(Req: THorseRequest): String;
//o GetUserFromToken cria um objeto novo a cada chamada.
var Usuario: TJSONObject;
begin
  Result:='';
  Usuario:=GetUserFromToken(Req);
  try
    if Assigned(Usuario) then Result:=Usuario.GetValue<String>('USU_APELIDO','');
  finally
    Usuario.Free;
  end;
end;

procedure SalvarArquivo(const FileName, Conteudo: String);
//UTF-8 sem BOM (o AnsiToUtf8 do Firenet).
begin
  TFile.WriteAllBytes(FileName,TEncoding.UTF8.GetBytes(Conteudo));
end;

function LerTexto(Req: THorseRequest): String;
//NCC_TEXTO: sem quebras de linha (a SEFAZ nao aceita no xCorrecao), de 15 a 1000 caracteres.
begin
  Result:=San(Req.ContentFields.Field('NCC_TEXTO').AsString,0);
  Result:=Trim(Result.Replace(#13#10,' ').Replace(#13,' ').Replace(#10,' '));
  if Length(Result)<15 then
  raise Exception.Create('O texto da carta de correção deve ter no mínimo 15 caracteres.');
  if Length(Result)>1000 then
  raise Exception.Create('O texto da carta de correção deve ter no máximo 1000 caracteres.');
end;

procedure AbrirNfe(DM: TDMFirenet; NFE_CODIGO: Integer);
begin
  DM.TBNfe.Close;
  DM.TBNfe.ParamByName('codigo').AsInteger:=NFE_CODIGO;
  DM.TBNfe.Open;
  if DM.TBNfe.IsEmpty then
  raise Exception.Create('NFe não encontrada.');
  DM.AbrirEmpresaParametros;
end;

procedure ConferirNfe(DM: TDMFirenet);
//CartasDeCorrecao1Click do FormNfe.
begin
  if DM.TBNfeNFE_STATUS.Value='A' then raise Exception.Create('Esta NFe ainda não foi finalizada.');
  if DM.TBNfeNFE_STATUS.Value='C' then raise Exception.Create('Esta NFe foi cancelada.');
  if DM.TBNfeNFE_STATUS.Value='I' then raise Exception.Create('Esta NFe foi inutilizada.');
end;

procedure AbrirCartas(DM: TDMFirenet; NFE_CODIGO: Integer);
begin
  DM.TBNfeCce.Close;
  DM.TBNfeCce.ParamByName('NFE_CODIGO').AsInteger:=NFE_CODIGO;
  DM.TBNfeCce.Open;
end;

procedure AbrirCarta(DM: TDMFirenet; NCC_CODIGO: Integer);
//a nota da carta e a carta (a TBNfeCce abre pelas cartas da nota).
var NFE_CODIGO: Integer;
begin
  if NCC_CODIGO=0 then
  raise Exception.Create('Carta de correção não informada.');
  DM.Query1.Close;
  DM.Query1.SQL.Text:='select NCC_NFE from NFECCE where NCC_CODIGO=:codigo';
  DM.Query1.ParamByName('codigo').AsInteger:=NCC_CODIGO;
  DM.Query1.Open;
  if DM.Query1.IsEmpty then
  raise Exception.Create('Carta de correção não encontrada.');
  NFE_CODIGO:=DM.Query1.FieldByName('NCC_NFE').AsInteger;
  DM.Query1.Close;
  AbrirNfe(DM,NFE_CODIGO);
  AbrirCartas(DM,NFE_CODIGO);
  if not DM.TBNfeCce.Locate('NCC_CODIGO',NCC_CODIGO,[]) then
  raise Exception.Create('Carta de correção não encontrada.');
end;

function MaiorSequencial(DM: TDMFirenet; NFE_CODIGO: Integer): Integer;
begin
  DM.Query1.Close;
  DM.Query1.SQL.Text:='select coalesce(max(NCC_SEQUENCIAL),0) as QTDE from NFECCE where NCC_NFE=:nota';
  DM.Query1.ParamByName('nota').AsInteger:=NFE_CODIGO;
  DM.Query1.Open;
  Result:=DM.Query1.FieldByName('QTDE').AsInteger;
  DM.Query1.Close;
end;

procedure AtualizarTotalNfe(DM: TDMFirenet; NFE_CODIGO: Integer);
//AfterPost/AfterDelete da TBNfeCce do Firenet: NFE_TOTALCCE = o maior sequencial das cartas da nota.
var Total: Integer;
begin
  Total:=MaiorSequencial(DM,NFE_CODIGO);
  DM.Query1.Close;
  DM.Query1.SQL.Text:='update NFE set NFE_TOTALCCE=:qtde where NFE_CODIGO=:codigo';
  DM.Query1.ParamByName('qtde').AsInteger:=Total;
  DM.Query1.ParamByName('codigo').AsInteger:=NFE_CODIGO;
  DM.Query1.ExecSQL;
end;

function PDFCCe(DM: TDMFirenet; NFE_CODIGO: Integer): String;
//GerarCCE do FormNfeCCe: todas as cartas protocoladas da nota (QY01 do NfeCCeFast), em PDF base64.
var
  Form: TFormNfeCCeFast;
  S: String;
begin
  AbrirNfe(DM,NFE_CODIGO);
  S:=Trim(DM.TBNfeNFE_CHAVEACESSO.Value);
  Insert('.',S,5); Insert('.',S,10); Insert('.',S,15); Insert('.',S,20); Insert('.',S,25); Insert('.',S,30); Insert('.',S,35);
  Insert('.',S,40); Insert('.',S,45); Insert('.',S,50);

  Form:=TFormNfeCCeFast.Create(nil);
  try
    //conexao da requisicao (a do .dfm aponta para o DM de projeto, que pode ser de outra empresa).
    Form.TR01.Connection:=DM.FDConnection1;
    Form.QY01.Connection:=DM.FDConnection1;
    Form.QY01.Close;
    Form.QY01.ParamByName('codigo').AsInteger:=NFE_CODIGO;
    Form.QY01.Open;
    if Form.QY01.IsEmpty then
    raise Exception.Create('Esta NFe não tem carta de correção protocolada.');
    Form.frxReport1.Variables['EMP_CNPJ']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
    Form.frxReport1.Variables['EMP_IE']:=QuotedStr(DM.TBEmpresaEMP_IE.Value);
    Form.frxReport1.Variables['EMP_NOME']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
    Form.frxReport1.Variables['CHAVEACESSO']:=QuotedStr(S);
    Form.frxReport1.Variables['ENDERECO']:=QuotedStr(DM.TBEmpresaEMP_ENDERECO.Value+',  '+
                                                     DM.TBEmpresaEMP_NUMERO.Value+' - '+
                                                     DM.TBEmpresaEMP_BAIRRO.Value+' - '+
                                                     DM.TBEmpresaEMP_CIDADE.Value+' - '+
                                                     DM.TBEmpresaEMP_ESTADO.Value+' - CEP: '+
                                                     DM.TBEmpresaEMP_CEP.Value+' - Fone: '+
                                                     DM.TBEmpresaEMP_FONE1.Value+' - '+
                                                     DM.TBEmpresaEMP_HOMEPAGE.Value);
    CarregarLogoSVGFast(DM,Form.frxReport1);
    Result:=ExportarRelatorioBase64(Form.frxReport1,Form.frxPDFExport1);
  finally
    Form.Free;
  end;
end;

end.
