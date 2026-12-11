//Atualizacoes:
//2026.12.11 - Criada: NFS-e no Angus (rota firenet/nfses), port do FormNfse, FormNfseItens, FormNfseLoc e FormNfseProtocolo do Firenet.
//             CRUD da capa e dos itens (calculos no DataModFirenet: CalcularTotaisNFSe/CalcularTotaisNFSeItens, como no DataMod),
//             duplicar, alterar campo mov. financeiro, atribuir novo lote, inutilizar (so no sistema), informar protocolo, localizar
//             no contas a receber e as leituras dos itens (produto, NBS e regra fiscal). Emissao, consulta e cancelamento ficam no
//             NfseEmissao; finalizacao no NfseFinalizacao; DANFSE, relatorio, arquivos XML e e-mail no NfseImpressao.
unit Firenet.Nfses;

//##############################################################################
// Regras do Firenet mantidas:                                                //
// - o lote (NFS_LOTE, numero da DPS) vem da tabela NFSECODIGO, como no       //
//   TBNfseBeforePost; o NFS_IDDPS e refeito a cada gravacao (CriarChaveDPS). //
// - so um item por nota (BitBtn1Click do FormNfse).                          //
// - a nota so muda em aberto e sem protocolo de autorizacao.                 //
// Diferencas de proposito:                                                   //
// - o tomador e copiado do cadastro do cliente a cada gravacao (no Angus os  //
//   campos sao so leitura), como na NF-e;                                    //
// - a TBNfseItens nao tem MasterSource: o NFS_CODIGO vai por parametro       //
//   (AbrirItens);                                                            //
// - o bloqueio do cliente com limite/debitos vencidos (DBEdit4Exit) nao foi  //
//   portado, como na venda e na NF-e do Phill.                               //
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
function Parametros(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Duplicar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function AlterarMovFinanceiro(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function NovoLote(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Inutilizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function InformarProtocolo(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function Movimentos(DM: TDMFirenet; Req: THorseRequest): TJSONObject;

function VisualizarItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function AtualizarItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function InserirItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function ExcluirItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function ExcluirItens(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function ProdutoItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function NbsItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
function RegraFiscalItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;

//usadas tambem pelo NfseEmissao, NfseFinalizacao e NfseImpressao.
procedure AbrirNfse(DM: TDMFirenet; NFS_CODIGO: Integer);
procedure AbrirItens(DM: TDMFirenet);
function RegistroNfse(DM: TDMFirenet): TJSONObject;
function VisualizarNfse(DM: TDMFirenet; NFS_CODIGO: Integer): TJSONObject;
procedure ConferirNfseAberta(DM: TDMFirenet);
function ApelidoUsuario(Req: THorseRequest): String;
function Digitos(const Texto: String): String;
function RetornoOK(Msg: TJSONValue): TJSONObject;
function RetornoErro(const Msg: String): TJSONObject;

const
  PrefixLog='FIRENET.NFSE: ';
  Campos='NFS_CODIGO, NFS_DTEMISSAO, NFS_NUMERONOTA, NFS_CLIENTE, NFS_TOMNOME, NFS_STATUS, NFS_TOTALSERVICOS, NFS_VALORLIQUIDO, '+
         'NFS_PROTOCOLO, NFS_VENDEDOR, VEN_NOME';

implementation
uses Acessos, Funcoes, FuncoesFirenet, Data.DB, FireDAC.Comp.Client, NfseEmissao, NfseFinalizacao, NfseImpressao, ZiparDFE;

//auxiliares (no fim da unit).
function Zeros(const Texto: String; Tamanho: Integer): String; forward;
function CriarChaveDPS(const Cidade, Documento, Serie, Numero: String): String; forward;
function ProximoLote(DM: TDMFirenet): Integer; forward;
procedure PrepararGravacao(DM: TDMFirenet; const Apelido: String); forward;
procedure CopiarTomador(DM: TDMFirenet); forward;
procedure ConferirCondicao(DM: TDMFirenet); forward;
procedure LerCampos(DM: TDMFirenet; Req: THorseRequest; Inserindo: Boolean); forward;
procedure LerCamposItem(DM: TDMFirenet; Req: THorseRequest); forward;


procedure RegistrarRotas;
begin
  THorse.AddCallback(FormMain.Privado()).Post('/firenet/nfses', VerificarOperacao);
  //controle de acessos (Acessos.pas). Livres: listar, parametros e as leituras dos itens (visualizarItem, produto, nbs e regrafiscal).
  RegistrarFuncao('firenet/nfses','visualizar',    'NFS-e','Visualizar');
  RegistrarFuncao('firenet/nfses','atualizar',     'NFS-e','Editar');
  RegistrarFuncao('firenet/nfses','inserir',       'NFS-e','Incluir');
  RegistrarFuncao('firenet/nfses','excluir',       'NFS-e','Excluir');
  RegistrarFuncao('firenet/nfses','atualizarItem', 'NFS-e','Editar item');
  RegistrarFuncao('firenet/nfses','inserirItem',   'NFS-e','Incluir item');
  RegistrarFuncao('firenet/nfses','excluirItem',   'NFS-e','Excluir item');
  RegistrarFuncao('firenet/nfses','excluiritens',  'NFS-e','Excluir todos os itens');
  RegistrarFuncao('firenet/nfses','duplicar',      'NFS-e','Duplicar NFS-e');
  RegistrarFuncao('firenet/nfses','movfinanceiro', 'NFS-e','Alterar campo movimentação financeiro');
  RegistrarFuncao('firenet/nfses','novolote',      'NFS-e','Atribuir novo lote');
  RegistrarFuncao('firenet/nfses','inutilizar',    'NFS-e','Inutilizar NFS-e');
  RegistrarFuncao('firenet/nfses','protocolo',     'NFS-e','Informar protocolo de autorização');
  RegistrarFuncao('firenet/nfses','receber',       'NFS-e','Localizar a NFS-e no contas a receber');
  RegistrarFuncao('firenet/nfses','enviar',        'NFS-e','Enviar NFS-e para a prefeitura');
  RegistrarFuncao('firenet/nfses','consultar',     'NFS-e','Buscar NFS-e na prefeitura');
  RegistrarFuncao('firenet/nfses','cancelar',      'NFS-e','Cancelar NFS-e na prefeitura (cancela as contas a receber)');
  RegistrarFuncao('firenet/nfses','finalizar',     'NFS-e','Finalizar NFS-e (contas a receber)');
  RegistrarFuncao('firenet/nfses','danfse',        'NFS-e','Imprimir DANFSE');
  RegistrarFuncao('firenet/nfses','arquivos',      'NFS-e','Ver os arquivos XML da NFS-e');
  RegistrarFuncao('firenet/nfses','xml',           'NFS-e','Baixar arquivo XML da NFS-e');
  RegistrarFuncao('firenet/nfses','zip',           'NFS-e','Baixar ZIP dos XMLs da NFS-e');
  RegistrarFuncao('firenet/nfses','associarxml',   'NFS-e','Associar arquivo XML baixado');
  RegistrarFuncao('firenet/nfses','email',         'NFS-e','Enviar NFS-e por e-mail');
  RegistrarFuncao('firenet/nfses','zipperiodo',    'NFS-e','Baixar ZIP dos XMLs do mês (NF-e, NFC-e, NFS-e, CT-e e MDF-e)');
  RegistrarFuncao('firenet/nfses','rel01',         'NFS-e','Relatório: NFSe no período');
  FormMain.Logar(PrefixLog+'Registrou rotas.');
end;

procedure VerificarOperacao(Req: THorseRequest; Res: THorseResponse; Next: TProc);
var
  DM: TDMFirenet;
  Retorno: TJSONObject;
  Operacao, Empresa: String;
begin
  DM:=nil;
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

      if Operacao='listar'         then Res.Send( Listar(DM,Req)              ).Status(200) else
      if Operacao='visualizar'     then Res.Send( Visualizar(DM,Req)          ).Status(200) else
      if Operacao='atualizar'      then Res.Send( Atualizar(DM,Req)           ).Status(200) else
      if Operacao='inserir'        then Res.Send( Inserir(DM,Req)             ).Status(200) else
      if Operacao='excluir'        then Res.Send( Excluir(DM,Req)             ).Status(200) else
      if Operacao='parametros'     then Res.Send( Parametros(DM,Req)          ).Status(200) else
      if Operacao='duplicar'       then Res.Send( Duplicar(DM,Req)            ).Status(200) else
      if Operacao='movfinanceiro'  then Res.Send( AlterarMovFinanceiro(DM,Req)).Status(200) else
      if Operacao='novolote'       then Res.Send( NovoLote(DM,Req)            ).Status(200) else
      if Operacao='inutilizar'     then Res.Send( Inutilizar(DM,Req)          ).Status(200) else
      if Operacao='protocolo'      then Res.Send( InformarProtocolo(DM,Req)   ).Status(200) else
      if Operacao='receber'        then Res.Send( Movimentos(DM,Req)          ).Status(200) else
      if Operacao='enviar'         then Res.Send( NfseEmissao.Enviar(DM,Req,Empresa)    ).Status(200) else
      if Operacao='consultar'      then Res.Send( NfseEmissao.Consultar(DM,Req,Empresa) ).Status(200) else
      if Operacao='cancelar'       then Res.Send( NfseEmissao.Cancelar(DM,Req,Empresa)  ).Status(200) else
      if Operacao='finalizar'      then Res.Send( NfseFinalizacao.Finalizar(DM,Req)     ).Status(200) else
      if Operacao='danfse'         then Res.Send( NfseImpressao.Danfse(DM,Req)                ).Status(200) else
      if Operacao='rel01'          then Res.Send( NfseImpressao.Relatorio(DM,Req)             ).Status(200) else
      if Operacao='arquivos'       then Res.Send( NfseImpressao.Arquivos(DM,Req,Empresa)      ).Status(200) else
      if Operacao='xml'            then Res.Send( NfseImpressao.ArquivoXML(DM,Req,Empresa)    ).Status(200) else
      if Operacao='zip'            then Res.Send( NfseImpressao.ZipNfse(DM,Req,Empresa)       ).Status(200) else
      if Operacao='associarxml'    then Res.Send( NfseImpressao.AssociarXML(DM,Req,Empresa)   ).Status(200) else
      if Operacao='email'          then Res.Send( NfseImpressao.Email(DM,Req,Empresa)         ).Status(200) else
      if Operacao='zipperiodo'     then Res.Send( ZiparDFE.ZipPeriodo(Req,Empresa)            ).Status(200) else

      if Operacao='visualizarItem' then Res.Send( VisualizarItem(DM,Req)  ).Status(200) else
      if Operacao='atualizarItem'  then Res.Send( AtualizarItem(DM,Req)   ).Status(200) else
      if Operacao='inserirItem'    then Res.Send( InserirItem(DM,Req)     ).Status(200) else
      if Operacao='excluirItem'    then Res.Send( ExcluirItem(DM,Req)     ).Status(200) else
      if Operacao='excluiritens'   then Res.Send( ExcluirItens(DM,Req)    ).Status(200) else
      if Operacao='produto'        then Res.Send( ProdutoItem(DM,Req)     ).Status(200) else
      if Operacao='nbs'            then Res.Send( NbsItem(DM,Req)         ).Status(200) else
      if Operacao='regrafiscal'    then Res.Send( RegraFiscalItem(DM,Req) ).Status(200) else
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

//###### CAPA #######

function Listar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//filtros do FormNfseLoc: periodo da emissao, codigo, cliente (codigo ou nome), numero da nota e status (T = todas).
var
  Pagina, Registros, Skip, NFS_CLIENTE, NFS_CODIGO, NFS_NUMERONOTA: Integer;
  Where, NFS_TOMNOME, NFS_STATUS: String;
  Retorno: TJSONObject;
  DataInicial, DataFinal: TDate;
begin
  try
    Pagina        :=SoNumeros(Req.ContentFields.Field('pagina').AsString);
    NFS_CLIENTE   :=Req.ContentFields.Field('NFS_CLIENTE').AsInteger;
    NFS_CODIGO    :=Req.ContentFields.Field('NFS_CODIGO').AsInteger;
    NFS_NUMERONOTA:=Req.ContentFields.Field('NFS_NUMERONOTA').AsInteger;
    NFS_TOMNOME   :=Trim(Req.ContentFields.Field('NFS_TOMNOME').AsString);
    NFS_STATUS    :=San(Req.ContentFields.Field('NFS_STATUS').AsString);
    DataInicial   :=Req.ContentFields.Field('datainicial').AsDate;
    DataFinal     :=Req.ContentFields.Field('datafinal').AsDate;
    if Pagina<1 then Pagina:=1;

    Where:=' (NFS_DTEMISSAO between :datainicial and :datafinal)';
    if NFS_CODIGO<>0     then Where:=Where+' and NFS_CODIGO=:codigo';
    if NFS_CLIENTE<>0    then Where:=Where+' and NFS_CLIENTE=:cliente';
    if NFS_NUMERONOTA<>0 then Where:=Where+' and NFS_NUMERONOTA=:numeronota';
    if NFS_TOMNOME<>''   then Where:=Where+' and NFS_TOMNOME like :nome';
    if (NFS_STATUS<>'') and (NFS_STATUS<>'T') then Where:=Where+' and NFS_STATUS=:status';

    FormMain.Logar(PrefixLog+'(listar) Pagina: '+Pagina.ToString+', CODIGO: '+NFS_CODIGO.ToString+', STATUS: '+NFS_STATUS+', NOME: '+NFS_TOMNOME);

    Registros:=StrToInt(FormMain.Edit2.Text);
    Skip:=Registros * (Pagina - 1);

    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select first('+Registros.ToString+') skip('+Skip.ToString+') '+Campos+' from NFSE '+
      'left join VENDEDORES on NFS_VENDEDOR=VEN_CODIGO '+
      'where '+Where+' order by NFS_CODIGO desc');
    DM.Query1.ParamByName('datainicial').AsDate:=DataInicial;
    DM.Query1.ParamByName('datafinal').AsDate:=DataFinal;
    if NFS_CODIGO<>0     then DM.Query1.ParamByName('codigo').AsInteger:=NFS_CODIGO;
    if NFS_CLIENTE<>0    then DM.Query1.ParamByName('cliente').AsInteger:=NFS_CLIENTE;
    if NFS_NUMERONOTA<>0 then DM.Query1.ParamByName('numeronota').AsInteger:=NFS_NUMERONOTA;
    if NFS_TOMNOME<>''   then DM.Query1.ParamByName('nome').AsString:=UpperCase(NFS_TOMNOME)+'%';
    if (NFS_STATUS<>'') and (NFS_STATUS<>'T') then DM.Query1.ParamByName('status').AsString:=NFS_STATUS;
    DM.Query1.Open;
    DM.Query1.FetchAll;

    Retorno:=TJSONObject.Create;
    Retorno.AddPair('erro','N');
    Retorno.AddPair('rpp',FormMain.Edit2.Text);
    Retorno.AddPair('contador',DM.Query1.RecordCount);
    Retorno.AddPair('msg',DM.Query1.ToJSONArray);
    DM.Query1.Close;
    Result:=Retorno;

  except on ex:exception do
    begin
      FormMain.Logar(PrefixLog+'(listar) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Visualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var NFS_CODIGO: Integer;
begin
  try
    NFS_CODIGO:=SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(visualizar) '+NFS_CODIGO.ToString);
    Result:=VisualizarNfse(DM,NFS_CODIGO);
    DM.TBNfse.Close;
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(visualizar) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Atualizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var NFS_CODIGO: Integer;
begin
  try
    NFS_CODIGO:=SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(atualizar) '+NFS_CODIGO.ToString);

    AbrirNfse(DM,NFS_CODIGO);
    ConferirNfseAberta(DM);

    DM.TBNfse.Edit;
    LerCampos(DM,Req,False);
    CopiarTomador(DM);
    ConferirCondicao(DM);
    PrepararGravacao(DM,ApelidoUsuario(Req));
    DM.TBNfse.Post;

    Result:=VisualizarNfse(DM,NFS_CODIGO);
  except on ex:Exception do
    begin
      if DM.TBNfse.State in [dsEdit,dsInsert] then DM.TBNfse.Cancel;
      FormMain.Logar(PrefixLog+'(atualizar) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Inserir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//TBNfseAfterInsert (padroes) + campos da tela. O lote vem do NFSECODIGO (TBNfseBeforePost) e o codigo do GEN_NFSE (RETURNING).
var Vendedor: Integer;
begin
  try
    FormMain.Logar(PrefixLog+'(inserir)');

    DM.AbrirEmpresaParametros;
    DM.TBNfse.Close;
    DM.TBNfse.ParamByName('codigo').AsInteger:=-1;
    DM.TBNfse.Open;
    DM.TBNfse.Insert;
    LerCampos(DM,Req,True);
    //vendedor: o da tela ou o do usuario (DM.UsuarioVendedor do TBNfseAfterInsert do Firenet).
    if DM.TBNfseNFS_VENDEDOR.IsNull then
    begin
      Vendedor:=VendedorUsuario(DM,Req);
      if Vendedor<>0 then DM.TBNfseNFS_VENDEDOR.Value:=Vendedor;
    end;
    CopiarTomador(DM);
    ConferirCondicao(DM);
    DM.TBNfseNFS_LOTE.Value:=ProximoLote(DM);
    PrepararGravacao(DM,ApelidoUsuario(Req));
    DM.TBNfse.Post;

    FormMain.Logar(PrefixLog+'(inserir) NFS-e '+DM.TBNfseNFS_CODIGO.AsString+', lote '+DM.TBNfseNFS_LOTE.AsString);
    Result:=VisualizarNfse(DM,DM.TBNfseNFS_CODIGO.Value);
  except on ex:Exception do
    begin
      if DM.TBNfse.State in [dsEdit,dsInsert] then DM.TBNfse.Cancel;
      FormMain.Logar(PrefixLog+'(inserir) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Excluir(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//os itens vao em cascata (FK NSI_NFSE).
var NFS_CODIGO: Integer;
begin
  try
    NFS_CODIGO:=SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString);
    if NFS_CODIGO=0 then
    raise Exception.Create('Código não informado');
    FormMain.Logar(PrefixLog+'(excluir) '+NFS_CODIGO.ToString);

    AbrirNfse(DM,NFS_CODIGO);
    ConferirNfseAberta(DM);
    DM.TBNfse.Delete;

    Result:=RetornoOK(TJSONString.Create('Registro eliminado com sucesso.'));
  except on ex:exception do
    begin
      FormMain.Logar(PrefixLog+'(excluir) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Parametros(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//padroes da NFS-e nova (TBNfseAfterInsert) e do item (TBNfseItensAfterInsert), e o ambiente (PAR_TIPOAMBIENTENFSE: 1 producao, 2 homologacao).
begin
  try
    FormMain.Logar(PrefixLog+'(parametros)');
    DM.Query1.Close;
    DM.Query1.SQL.Clear;
    DM.Query1.SQL.Add(
      'select PAR_TIPOAMBIENTENFSE, PAR_NFSESERIE, PAR_NFSERETENCAO, PAR_NFSERETENCAORESP, PAR_NFSEINFOADICIONAIS, PAR_NFSESERVICO, '+
      'PAR_NFSEPROVEDOR, PAR_NFSEVERSAO, ISS_DESCRICAO, ISS_ALIQUOTAMUNICIPAL, EMP_CIDADE, EMP_CIDADECODIGO, EMP_ENQUADRAMENTO '+
      'from PARAMETROS '+
      'left join ISS on PAR_NFSESERVICO=ISS_CODIGO '+
      'left join EMPRESA on EMP_CODIGO=1 '+
      'where PAR_CODIGO=1');
    DM.Query1.Open;
    Result:=RetornoOK(DM.Query1.ToJSONObject);
    DM.Query1.Close;
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(parametros) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Duplicar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//DuplicarNota1Click do FormNfse: copia a capa e os itens numa nota nova em aberto, com lote novo, emissao hoje e o vendedor do usuario;
//os dados da autorizacao, do cancelamento, da baixa e do pedido ficam vazios. Depois recalcula os totais.
const
  NaoCopiar=',NFS_BAIXADATA,NFS_BAIXAPOR,NFS_CANCELAMENTOCODIGO,NFS_CANCELAMENTODATA,NFS_CANCELAMENTOHORA,NFS_CANCELAMENTOMOTIVO,'+
            'NFS_CHAVEACESSO,NFS_CODIGO,NFS_IDDPS,NFS_LINK,NFS_LOTE,NFS_NUMERONOTA,NFS_PROTOCOLO,NFS_PROTOCOLODH,NFS_RECIBO,'+
            'NFS_RECIBODH,NFS_VENDA,NFS_CONSULTADA,NFS_DTATUALIZACAO,NFS_DTCADASTRO,NFS_DTEMISSAO,NFS_HRATUALIZACAO,NFS_HRCADASTRO,'+
            'NFS_STATUS,NFS_USUARIO,NFS_VENDEDOR,NFS_CONDICAOMEMO,';
var
  NFS_CODIGO, NovoCodigo, Vendedor, I: Integer;
  Origem, OrigemItens: TFDQuery;
  F, O: TField;
  Apelido: String;
begin
  Origem:=nil;
  OrigemItens:=nil;
  try
    try
      NFS_CODIGO:=SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString);
      Apelido:=ApelidoUsuario(Req);
      FormMain.Logar(PrefixLog+'(duplicar) '+NFS_CODIGO.ToString+' por '+Apelido);

      Origem:=TFDQuery.Create(nil);
      Origem.Connection:=DM.FDConnection1;
      Origem.SQL.Text:='select * from NFSE where NFS_CODIGO=:codigo';
      Origem.ParamByName('codigo').AsInteger:=NFS_CODIGO;
      Origem.Open;
      if Origem.IsEmpty then
      raise Exception.Create('Nenhuma NFS-e selecionada.');

      OrigemItens:=TFDQuery.Create(nil);
      OrigemItens.Connection:=DM.FDConnection1;
      OrigemItens.SQL.Text:='select * from NFSEITENS where NSI_NFSE=:codigo order by NSI_CODIGO';
      OrigemItens.ParamByName('codigo').AsInteger:=NFS_CODIGO;
      OrigemItens.Open;

      //capa.
      DM.AbrirEmpresaParametros;
      DM.TBNfse.Close;
      DM.TBNfse.ParamByName('codigo').AsInteger:=-1;
      DM.TBNfse.Open;
      DM.TBNfse.Insert;
      for I:=0 to DM.TBNfse.FieldCount-1 do
      begin
        F:=DM.TBNfse.Fields[I];
        if Pos(','+F.FieldName+',',NaoCopiar)>0 then Continue;
        O:=Origem.FindField(F.FieldName);
        if Assigned(O) then F.Value:=O.Value;
      end;
      DM.TBNfseNFS_CONSULTADA.Value:='N';
      DM.TBNfseNFS_DTCADASTRO.Value:=Date;
      DM.TBNfseNFS_HRCADASTRO.Value:=Time;
      DM.TBNfseNFS_DTEMISSAO.Value:=Date;
      DM.TBNfseNFS_STATUS.Value:='A';
      Vendedor:=VendedorUsuario(DM,Req);
      if Vendedor=0 then Vendedor:=Origem.FieldByName('NFS_VENDEDOR').AsInteger;
      if Vendedor<>0 then DM.TBNfseNFS_VENDEDOR.Value:=Vendedor;
      DM.TBNfseNFS_LOTE.Value:=ProximoLote(DM);
      PrepararGravacao(DM,Apelido);
      DM.TBNfse.Post;
      NovoCodigo:=DM.TBNfseNFS_CODIGO.Value;

      //itens (o BeforePost da TBNfseItens recalcula cada um, como os itens novos).
      AbrirNfse(DM,NovoCodigo);
      AbrirItens(DM);
      while not OrigemItens.Eof do
      begin
        DM.TBNfseItens.Insert;
        for I:=0 to DM.TBNfseItens.FieldCount-1 do
        begin
          F:=DM.TBNfseItens.Fields[I];
          if (F.FieldName='NSI_CODIGO') or (F.FieldName='NSI_NFSE') then Continue;
          O:=OrigemItens.FindField(F.FieldName);
          if Assigned(O) then F.Value:=O.Value;
        end;
        DM.TBNfseItensNSI_NFSE.Value:=NovoCodigo;
        DM.TBNfseItens.Post;
        OrigemItens.Next;
      end;
      DM.TBNfseItens.Close;

      //localiza a nova nota e calcula os totais.
      AbrirNfse(DM,NovoCodigo);
      DM.CalcularTotaisNFSe(True);

      FormMain.Logar(PrefixLog+'(duplicar) nova NFS-e '+NovoCodigo.ToString);
      Result:=VisualizarNfse(DM,NovoCodigo);
    except on ex:Exception do
      begin
        if DM.TBNfseItens.State in [dsEdit,dsInsert] then DM.TBNfseItens.Cancel;
        if DM.TBNfse.State in [dsEdit,dsInsert] then DM.TBNfse.Cancel;
        FormMain.Logar(PrefixLog+'(duplicar) '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    OrigemItens.Free;
    Origem.Free;
  end;
end;

function AlterarMovFinanceiro(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//AlterarCampoMovimentacaoFinanceiro1Click: so nota em aberto. Devolve a nota (visualizar).
var NFS_CODIGO: Integer;
begin
  try
    NFS_CODIGO:=SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(movfinanceiro) '+NFS_CODIGO.ToString);
    AbrirNfse(DM,NFS_CODIGO);
    if DM.TBNfseNFS_STATUS.Value<>'A' then
    raise Exception.Create('Esta nota não está em aberto.');

    DM.TBNfse.Edit;
    if DM.TBNfseNFS_MOVIMENTAFINANCEIRO.Value='S' then
    DM.TBNfseNFS_MOVIMENTAFINANCEIRO.Value:='N' else
    DM.TBNfseNFS_MOVIMENTAFINANCEIRO.Value:='S';
    DM.TBNfseNFS_DTATUALIZACAO.Value:=Date;
    DM.TBNfseNFS_HRATUALIZACAO.Value:=Time;
    DM.TBNfseNFS_USUARIO.Value:=Copy(ApelidoUsuario(Req),1,DM.TBNfseNFS_USUARIO.Size);
    DM.CalcularTotaisNFSe(False); //refaz a simulacao da condicao (com ou sem financeiro).
    DM.TBNfse.Post;

    Result:=VisualizarNfse(DM,NFS_CODIGO);
  except on ex:Exception do
    begin
      if DM.TBNfse.State in [dsEdit,dsInsert] then DM.TBNfse.Cancel;
      FormMain.Logar(PrefixLog+'(movfinanceiro) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function NovoLote(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//AtribuirNovoLote1Click: nota em aberto e sem protocolo recebe o proximo lote (e o Id da DPS e refeito).
var NFS_CODIGO: Integer;
begin
  try
    NFS_CODIGO:=SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(novolote) '+NFS_CODIGO.ToString);
    AbrirNfse(DM,NFS_CODIGO);
    if DM.TBNfseNFS_STATUS.Value<>'A' then
    raise Exception.Create('Esta NFS-e não está em aberto.');
    if Trim(DM.TBNfseNFS_PROTOCOLO.Value)<>'' then
    raise Exception.Create('Esta NFS-e já está autorizada para uso.');

    DM.TBNfse.Edit;
    DM.TBNfseNFS_LOTE.Value:=ProximoLote(DM);
    PrepararGravacao(DM,ApelidoUsuario(Req));
    DM.TBNfse.Post;

    Result:=VisualizarNfse(DM,NFS_CODIGO);
  except on ex:Exception do
    begin
      if DM.TBNfse.State in [dsEdit,dsInsert] then DM.TBNfse.Cancel;
      FormMain.Logar(PrefixLog+'(novolote) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Inutilizar(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//InutilizarNota1Click: so muda o status para I (a NFS-e nao tem inutilizacao na prefeitura). Nota em aberto e sem protocolo.
var NFS_CODIGO: Integer;
begin
  try
    NFS_CODIGO:=SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(inutilizar) '+NFS_CODIGO.ToString);
    AbrirNfse(DM,NFS_CODIGO);
    if Trim(DM.TBNfseNFS_PROTOCOLO.Value)<>'' then
    raise Exception.Create('Esta nota já foi autorizada para uso. Não é possível inutilizar.');
    if DM.TBNfseNFS_STATUS.Value<>'A' then
    raise Exception.Create('Somente notas em aberto podem ser inutilizadas.');

    DM.TBNfse.Edit;
    DM.TBNfseNFS_STATUS.Value:='I';
    DM.TBNfseNFS_DTATUALIZACAO.Value:=Date;
    DM.TBNfseNFS_HRATUALIZACAO.Value:=Time;
    DM.TBNfseNFS_USUARIO.Value:=Copy(ApelidoUsuario(Req),1,DM.TBNfseNFS_USUARIO.Size);
    DM.TBNfse.Post;

    Result:=VisualizarNfse(DM,NFS_CODIGO);
  except on ex:Exception do
    begin
      if DM.TBNfse.State in [dsEdit,dsInsert] then DM.TBNfse.Cancel;
      FormMain.Logar(PrefixLog+'(inutilizar) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function InformarProtocolo(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//InformarProtocoloDataEHoraDeAutorizacao1Click/FormNfseProtocolo: NUMERONOTA, PROTOCOLO e DATAHORA (texto, como no Firenet).
var
  NFS_CODIGO, Numero: Integer;
  Protocolo, DataHora: String;
begin
  try
    NFS_CODIGO:=SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString);
    Numero:=Req.ContentFields.Field('NUMERONOTA').AsInteger;
    Protocolo:=Trim(Req.ContentFields.Field('PROTOCOLO').AsString);
    DataHora:=Trim(Req.ContentFields.Field('DATAHORA').AsString);
    FormMain.Logar(PrefixLog+'(protocolo) '+NFS_CODIGO.ToString);

    AbrirNfse(DM,NFS_CODIGO);
    if DM.TBNfseNFS_STATUS.Value='F' then
    raise Exception.Create('Esta NFS-e já foi finalizada.');
    if DM.TBNfseNFS_STATUS.Value='C' then
    raise Exception.Create('Esta NFS-e já está cancelada.');
    if (DM.TBNfseNFS_STATUS.Value='A') and (Trim(DM.TBNfseNFS_PROTOCOLO.Value)<>'') then
    raise Exception.Create('Esta NFS-e já tem o protocolo informado.');
    if Numero<=0 then raise Exception.Create('Informe o número da NFS-e.');
    if Protocolo='' then raise Exception.Create('Informe o protocolo de autorização.');
    if DataHora='' then raise Exception.Create('Informe a data e a hora do protocolo.');

    DM.TBNfse.Edit;
    DM.TBNfseNFS_NUMERONOTA.Value:=Numero;
    DM.TBNfseNFS_PROTOCOLO.Value:=Copy(Protocolo,1,DM.TBNfseNFS_PROTOCOLO.Size);
    DM.TBNfseNFS_PROTOCOLODH.Value:=Copy(DataHora,1,DM.TBNfseNFS_PROTOCOLODH.Size);
    DM.TBNfseNFS_DTATUALIZACAO.Value:=Date;
    DM.TBNfseNFS_HRATUALIZACAO.Value:=Time;
    DM.TBNfseNFS_USUARIO.Value:=Copy(ApelidoUsuario(Req),1,DM.TBNfseNFS_USUARIO.Size);
    DM.TBNfse.Post;

    Result:=VisualizarNfse(DM,NFS_CODIGO);
  except on ex:Exception do
    begin
      if DM.TBNfse.State in [dsEdit,dsInsert] then DM.TBNfse.Cancel;
      FormMain.Logar(PrefixLog+'(protocolo) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function Movimentos(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//LocalizarNotanoContasaReceber1Click: contas a receber 'NFSE-<codigo>/<parcela>' (so nota fora de aberto). Mesmas colunas da op
//receber de firenet/nfes (o Angus usa o NfesMovimentos).
var NFS_CODIGO: Integer;
begin
  try
    NFS_CODIGO:=SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(receber) '+NFS_CODIGO.ToString);
    AbrirNfse(DM,NFS_CODIGO);
    if DM.TBNfseNFS_STATUS.Value='A' then
    raise Exception.Create('Nota não finalizada ou não cancelada.');

    DM.Query1.Close;
    DM.Query1.SQL.Text:=
      'select REE_CODIGO, REE_NUMDOCTO, REE_PARCELANUM, REE_PARCELAQTDE, REE_DTEMISSAO, REE_DTVENCIMENTO, '+
      'REE_DTPAGAMENTO, REE_VALOR, REE_VALORPAGO, REE_STATUS, REE_CLIENTE, CLI_NOME, REE_DESCRICAO from RECEBER '+
      'left join CLIENTES on REE_CLIENTE=CLI_CODIGO '+
      'where REE_NUMDOCTO like :documento order by REE_NUMDOCTO, REE_DTVENCIMENTO';
    DM.Query1.ParamByName('documento').AsString:='NFSE-'+NFS_CODIGO.ToString+'/%';
    DM.Query1.Open;
    Result:=RetornoOK(DM.Query1.ToJSONArray);
    DM.Query1.Close;
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(receber) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

//###### ITENS #######

function VisualizarItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var NFS_CODIGO, NSI_CODIGO: Integer;
begin
  try
    NFS_CODIGO:=SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString);
    NSI_CODIGO:=SoNumeros(Req.ContentFields.Field('NSI_CODIGO').AsString);
    AbrirNfse(DM,NFS_CODIGO);
    AbrirItens(DM);
    if not DM.TBNfseItens.Locate('NSI_CODIGO',NSI_CODIGO,[]) then
    raise Exception.Create('Item não encontrado.');
    Result:=RetornoOK(DM.TBNfseItens.ToJSONObject);
    DM.TBNfseItens.Close;
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(visualizarItem) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function InserirItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//BitBtn1Click do FormNfse (so um item por nota) + FormNfseItens. Devolve a nota (visualizar).
var NFS_CODIGO: Integer;
begin
  try
    NFS_CODIGO:=SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(inserirItem) '+NFS_CODIGO.ToString);
    AbrirNfse(DM,NFS_CODIGO);
    ConferirNfseAberta(DM);
    AbrirItens(DM);
    if not DM.TBNfseItens.IsEmpty then
    raise Exception.Create('No momento, é permitido apenas um item por nota.');

    DM.TBNfseItens.Insert; //TBNfseItensAfterInsert: padroes e o servico padrao.
    LerCamposItem(DM,Req);
    DM.TBNfseItens.Post;   //TBNfseItensBeforePost: calculos do item.
    DM.TBNfseItens.Close;

    DM.CalcularTotaisNFSe(True);
    Result:=VisualizarNfse(DM,NFS_CODIGO);
  except on ex:Exception do
    begin
      if DM.TBNfseItens.State in [dsEdit,dsInsert] then DM.TBNfseItens.Cancel;
      if DM.TBNfse.State in [dsEdit,dsInsert] then DM.TBNfse.Cancel;
      FormMain.Logar(PrefixLog+'(inserirItem) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function AtualizarItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
var NFS_CODIGO, NSI_CODIGO: Integer;
begin
  try
    NFS_CODIGO:=SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString);
    NSI_CODIGO:=SoNumeros(Req.ContentFields.Field('NSI_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(atualizarItem) '+NFS_CODIGO.ToString+'/'+NSI_CODIGO.ToString);
    AbrirNfse(DM,NFS_CODIGO);
    ConferirNfseAberta(DM);
    AbrirItens(DM);
    if not DM.TBNfseItens.Locate('NSI_CODIGO',NSI_CODIGO,[]) then
    raise Exception.Create('Item não encontrado.');

    DM.TBNfseItens.Edit;
    LerCamposItem(DM,Req);
    DM.TBNfseItens.Post;
    DM.TBNfseItens.Close;

    DM.CalcularTotaisNFSe(True);
    Result:=VisualizarNfse(DM,NFS_CODIGO);
  except on ex:Exception do
    begin
      if DM.TBNfseItens.State in [dsEdit,dsInsert] then DM.TBNfseItens.Cancel;
      if DM.TBNfse.State in [dsEdit,dsInsert] then DM.TBNfse.Cancel;
      FormMain.Logar(PrefixLog+'(atualizarItem) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function ExcluirItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//BitBtn2Click do FormNfse.
var NFS_CODIGO, NSI_CODIGO: Integer;
begin
  try
    NFS_CODIGO:=SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString);
    NSI_CODIGO:=SoNumeros(Req.ContentFields.Field('NSI_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(excluirItem) '+NFS_CODIGO.ToString+'/'+NSI_CODIGO.ToString);
    AbrirNfse(DM,NFS_CODIGO);
    ConferirNfseAberta(DM);
    AbrirItens(DM);
    if not DM.TBNfseItens.Locate('NSI_CODIGO',NSI_CODIGO,[]) then
    raise Exception.Create('Item não encontrado.');
    DM.TBNfseItens.Delete;
    DM.TBNfseItens.Close;

    DM.CalcularTotaisNFSe(True);
    Result:=VisualizarNfse(DM,NFS_CODIGO);
  except on ex:Exception do
    begin
      if DM.TBNfse.State in [dsEdit,dsInsert] then DM.TBNfse.Cancel;
      FormMain.Logar(PrefixLog+'(excluirItem) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function ExcluirItens(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//BitBtn7Click do FormNfse (eliminar todos os itens).
var NFS_CODIGO: Integer;
begin
  try
    NFS_CODIGO:=SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(excluiritens) '+NFS_CODIGO.ToString);
    AbrirNfse(DM,NFS_CODIGO);
    ConferirNfseAberta(DM);
    AbrirItens(DM);
    if DM.TBNfseItens.IsEmpty then
    raise Exception.Create('Não existe nenhum item para excluir.');
    DM.TBNfseItens.First;
    while not DM.TBNfseItens.Eof do
    DM.TBNfseItens.Delete;
    DM.TBNfseItens.Close;

    DM.CalcularTotaisNFSe(True);
    Result:=VisualizarNfse(DM,NFS_CODIGO);
  except on ex:Exception do
    begin
      if DM.TBNfse.State in [dsEdit,dsInsert] then DM.TBNfse.Cancel;
      FormMain.Logar(PrefixLog+'(excluiritens) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function ProdutoItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//DBEdit2Exit/PngSpeedButton1Click do FormNfseItens: PRO_CODIGO devolve o nome, a aliquota do ISS (PRO_ALIQISS), o NBS e o tipo de
//servico do produto, com as descricoes. Os campos vao com os nomes do item (NSI_*), e o Angus aplica.
var PRO_CODIGO: Integer;
    Registro: TJSONObject;
begin
  try
    PRO_CODIGO:=SoNumeros(Req.ContentFields.Field('PRO_CODIGO').AsString);
    DM.Query1.Close;
    DM.Query1.SQL.Text:='select PRO_CODIGO, PRO_NOME, PRO_ALIQISS, PRO_NBS, PRO_TIPOISS, ISS_DESCRICAO, NBS_DESCRICAO from PRODUTOS '+
                        'left join ISS on PRO_TIPOISS=ISS_CODIGO '+
                        'left join NBS on PRO_NBS=NBS_CODIGO '+
                        'where PRO_CODIGO=:produto';
    DM.Query1.ParamByName('produto').AsInteger:=PRO_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Produto não encontrado.');
    Registro:=TJSONObject.Create;
    Registro.AddPair('NSI_PRODUTO',TJSONNumber.Create(DM.Query1.FieldByName('PRO_CODIGO').AsInteger));
    Registro.AddPair('PRO_NOME',DM.Query1.FieldByName('PRO_NOME').AsString);
    Registro.AddPair('NSI_ALIQUOTA',TJSONNumber.Create(DM.Query1.FieldByName('PRO_ALIQISS').AsExtended));
    Registro.AddPair('NSI_NBS',DM.Query1.FieldByName('PRO_NBS').AsString);
    Registro.AddPair('NBS_DESCRICAO',DM.Query1.FieldByName('NBS_DESCRICAO').AsString);
    Registro.AddPair('NSI_SERVICO',DM.Query1.FieldByName('PRO_TIPOISS').AsString);
    Registro.AddPair('ISS_DESCRICAO',DM.Query1.FieldByName('ISS_DESCRICAO').AsString);
    DM.Query1.Close;
    Result:=RetornoOK(Registro);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(produto) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function NbsItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//LocNbsExit do FuncoesFirenet: NBS_CODIGO devolve a descricao (o Phill nao tem a rota das NBS).
var Registro: TJSONObject;
begin
  try
    DM.Query1.Close;
    DM.Query1.SQL.Text:='select NBS_CODIGO, NBS_DESCRICAO from NBS where NBS_CODIGO=:codigo';
    DM.Query1.ParamByName('codigo').AsString:=Trim(Req.ContentFields.Field('NBS_CODIGO').AsString);
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('NBS não encontrado.');
    Registro:=DM.Query1.ToJSONObject;
    DM.Query1.Close;
    Result:=RetornoOK(Registro);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(nbs) '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

function RegraFiscalItem(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//PngBitBtn1Click do FormNfseItens (aplicar regra fiscal): RGF_CODIGO devolve CBS, reducoes, classificacoes e CSTs com os nomes do
//item (NSI_*). So leitura: o Angus aplica no item.
var
  RGF_CODIGO: Integer;
  Valores: TJSONObject;
begin
  try
    RGF_CODIGO:=SoNumeros(Req.ContentFields.Field('RGF_CODIGO').AsString);
    FormMain.Logar(PrefixLog+'(regrafiscal) '+RGF_CODIGO.ToString);
    DM.Query1.Close;
    DM.Query1.SQL.Text:=
      'select RGF_DESCRICAO, RGF_ALIQCBS, RGF_CLASSTRIBIBSCBS, RGF_CLASSTRIBIS, RGF_CSTIBSCBS, RGF_CSTIS, '+
      'IBSCBS.CLT_ALIQCBSRED as CLT_ALIQCBSRED_IC, IBSCBS.CLT_ALIQIBSRED as CLT_ALIQIBSRED_IC '+
      'from REGRASFISCAIS '+
      'left join CLASSTRIB IBSCBS on RGF_CLASSTRIBIBSCBS=IBSCBS.CLT_CODIGO '+
      'where RGF_CODIGO=:regra';
    DM.Query1.ParamByName('regra').AsInteger:=RGF_CODIGO;
    DM.Query1.Open;
    if DM.Query1.IsEmpty then
    raise Exception.Create('Regra fiscal não localizada.');

    Valores:=TJSONObject.Create;
    Valores.AddPair('RGF_DESCRICAO',      DM.Query1.FieldByName('RGF_DESCRICAO').AsString);
    Valores.AddPair('NSI_ALIQCBS',        TJSONNumber.Create(DM.Query1.FieldByName('RGF_ALIQCBS').AsExtended));
    Valores.AddPair('NSI_ALIQCBSRED',     TJSONNumber.Create(DM.Query1.FieldByName('CLT_ALIQCBSRED_IC').AsExtended));
    Valores.AddPair('NSI_ALIQIBSMUNRED',  TJSONNumber.Create(DM.Query1.FieldByName('CLT_ALIQIBSRED_IC').AsExtended));
    Valores.AddPair('NSI_ALIQIBSUFRED',   TJSONNumber.Create(DM.Query1.FieldByName('CLT_ALIQIBSRED_IC').AsExtended));
    Valores.AddPair('NSI_CLASSTRIBIBSCBS',DM.Query1.FieldByName('RGF_CLASSTRIBIBSCBS').AsString);
    Valores.AddPair('NSI_CLASSTRIBIS',    DM.Query1.FieldByName('RGF_CLASSTRIBIS').AsString);
    Valores.AddPair('NSI_CSTIBSCBS',      Copy(DM.Query1.FieldByName('RGF_CSTIBSCBS').AsString,1,3));
    Valores.AddPair('NSI_CSTIS',          Copy(DM.Query1.FieldByName('RGF_CSTIS').AsString,1,3));
    DM.Query1.Close;
    Result:=RetornoOK(Valores);
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(regrafiscal) '+ex.Message);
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

function Digitos(const Texto: String): String;
//so os numeros do texto (LimparFormatacao do Firenet).
var i: Integer;
begin
  Result:='';
  for i:=1 to Length(Texto) do
    if CharInSet(Texto[i],['0'..'9']) then Result:=Result+Texto[i];
end;

function Zeros(const Texto: String; Tamanho: Integer): String;
//AlignText(Texto,'0',Tamanho,taRight) do Firenet.
begin
  Result:=Copy(Texto,1,Tamanho);
  while Length(Result)<Tamanho do Result:='0'+Result;
end;

function CriarChaveDPS(const Cidade, Documento, Serie, Numero: String): String;
//CriarChaveDPS do Funcoes1 do Firenet. Identificador de 45 posicoes da DPS: "DPS" + cod. municipio (7) + tipo de inscricao federal (1)
//+ inscricao federal (14, CPF com zeros a esquerda) + serie da DPS (5) + numero da DPS (15).
var Doc, TipoInscricao: String;
begin
  Doc:=Digitos(Documento);
  if Length(Doc)=11 then TipoInscricao:='1' else TipoInscricao:='2'; //1 cpf, 2 cnpj.
  Result:='DPS'+Zeros(Cidade,7)+TipoInscricao+Zeros(Doc,14)+Zeros(Serie,5)+Zeros(Numero,15);
end;

procedure AbrirNfse(DM: TDMFirenet; NFS_CODIGO: Integer);
begin
  DM.TBNfse.Close;
  DM.TBNfse.ParamByName('codigo').AsInteger:=NFS_CODIGO;
  DM.TBNfse.Open;
  if DM.TBNfse.IsEmpty then
  raise Exception.Create('Nenhuma NFS-e selecionada.');
end;

procedure AbrirItens(DM: TDMFirenet);
//a TBNfseItens nao tem MasterSource no DM do Phill: o NFS_CODIGO vai por parametro.
begin
  DM.TBNfseItens.Close;
  DM.TBNfseItens.ParamByName('NFS_CODIGO').AsInteger:=DM.TBNfseNFS_CODIGO.Value;
  DM.TBNfseItens.Open;
end;

function RegistroNfse(DM: TDMFirenet): TJSONObject;
//a nota atual da TBNfse com os itens (ITENS).
begin
  AbrirItens(DM);
  Result:=DM.TBNfse.ToJSONObject;
  Result.AddPair('ITENS',DM.TBNfseItens.ToJSONArray);
  DM.TBNfseItens.Close;
end;

function VisualizarNfse(DM: TDMFirenet; NFS_CODIGO: Integer): TJSONObject;
begin
  AbrirNfse(DM,NFS_CODIGO);
  Result:=RetornoOK(RegistroNfse(DM));
end;

procedure ConferirNfseAberta(DM: TDMFirenet);
//TBNfseAfterEdit do DataMod do Firenet: depois de autorizada (protocolo), finalizada, cancelada ou inutilizada, a NFS-e nao muda mais.
begin
  if DM.TBNfseNFS_STATUS.Value='F' then
  raise Exception.Create('Não é possível alterar uma nota já finalizada.');
  if DM.TBNfseNFS_STATUS.Value='C' then
  raise Exception.Create('Não é possível alterar uma nota cancelada.');
  if DM.TBNfseNFS_STATUS.Value='I' then
  raise Exception.Create('Não é possível alterar uma nota inutilizada.');
  if Trim(DM.TBNfseNFS_PROTOCOLO.Value)<>'' then
  raise Exception.Create('Esta NFS-e já foi autorizada para uso. Proceda com a finalização.');
  if DM.TBNfseNFS_STATUS.Value<>'A' then
  raise Exception.Create('Esta NFS-e não está em aberto.');
end;

function ProximoLote(DM: TDMFirenet): Integer;
//TBNfseBeforePost/AtribuirNovoLote1Click do Firenet: o lote (numero da DPS) e o NFSECODIGO + 1.
begin
  DM.TBNfseCodigo.Close;
  DM.TBNfseCodigo.Open;
  if DM.TBNfseCodigo.IsEmpty then
  raise Exception.Create('A tabela NFSECODIGO está vazia: não foi possível gerar o lote da NFS-e.');
  DM.TBNfseCodigo.Edit;
  DM.TBNfseCodigoNFS_CODIGO.Value:=DM.TBNfseCodigoNFS_CODIGO.Value+1;
  DM.TBNfseCodigo.Post;
  Result:=DM.TBNfseCodigoNFS_CODIGO.Value;
  DM.TBNfseCodigo.Close;
end;

procedure PrepararGravacao(DM: TDMFirenet; const Apelido: String);
//TBNfseBeforePost do Firenet (sem o lote, que so muda na inclusao e no novolote): auditoria, Id da DPS e totais.
begin
  DM.AbrirEmpresaParametros;
  DM.TBNfseNFS_DTATUALIZACAO.Value:=Date;
  DM.TBNfseNFS_HRATUALIZACAO.Value:=Time;
  DM.TBNfseNFS_USUARIO.Value:=Copy(Apelido,1,DM.TBNfseNFS_USUARIO.Size);
  DM.TBNfseNFS_IDDPS.Value:=CriarChaveDPS(DM.TBEmpresaEMP_CIDADECODIGO.AsString,DM.TBEmpresaEMP_CNPJ.Value,DM.TBNfseNFS_SERIE.Value,
                                          DM.TBNfseNFS_LOTE.AsString);
  DM.CalcularTotaisNFSe(False); //dentro da rotina atualiza o memo da condicao.
end;

procedure CopiarTomador(DM: TDMFirenet);
//tomador a partir do cadastro do cliente (DBEdit4Exit do FormNfse do Firenet). No Angus esses campos sao so leitura e sao copiados a
//cada gravacao, como na NF-e.
var Q: TFDQuery;

  procedure Copiar(Destino: TField; const Origem: String);
  begin
    Destino.AsVariant:=Q.FieldByName(Origem).AsVariant;
  end;

begin
  if DM.TBNfseNFS_CLIENTE.IsNull or (DM.TBNfseNFS_CLIENTE.Value=0) then
  raise Exception.Create('Informe o cliente (tomador do serviço).');
  Q:=TFDQuery.Create(nil);
  try
    Q.Connection:=DM.FDConnection1;
    Q.SQL.Text:='select CLI_BAIRRO, CLI_CEP, CLI_CIDADE, CLI_CIDADECODIGO, CLI_CNPJ, CLI_COMPLEMENTO, CLI_CONTATO, CLI_CPF, CLI_EMAIL, '+
                'CLI_ENDERECO, CLI_ESTADO, CLI_ESTADOCODIGO, CLI_FONE1, CLI_FONE2, CLI_IE, CLI_IM, CLI_NOME, CLI_NUMERO, CLI_PAIS, '+
                'CLI_PAISCODIGO, CLI_SITE, CLI_TIPOPESSOA from CLIENTES where CLI_CODIGO=:cliente';
    Q.ParamByName('cliente').AsInteger:=DM.TBNfseNFS_CLIENTE.Value;
    Q.Open;
    if Q.IsEmpty then
    raise Exception.Create('Cliente não encontrado.');
    Copiar(DM.TBNfseNFS_TOMBAIRRO,'CLI_BAIRRO');
    Copiar(DM.TBNfseNFS_TOMCEP,'CLI_CEP');
    Copiar(DM.TBNfseNFS_TOMCIDADE,'CLI_CIDADE');
    Copiar(DM.TBNfseNFS_TOMCIDADECODIGO,'CLI_CIDADECODIGO');
    Copiar(DM.TBNfseNFS_TOMCNPJ,'CLI_CNPJ');
    Copiar(DM.TBNfseNFS_TOMCOMPLEMENTO,'CLI_COMPLEMENTO');
    Copiar(DM.TBNfseNFS_TOMCONTATO,'CLI_CONTATO');
    Copiar(DM.TBNfseNFS_TOMCPF,'CLI_CPF');
    Copiar(DM.TBNfseNFS_TOMEMAIL,'CLI_EMAIL');
    Copiar(DM.TBNfseNFS_TOMENDERECO,'CLI_ENDERECO');
    Copiar(DM.TBNfseNFS_TOMESTADO,'CLI_ESTADO');
    Copiar(DM.TBNfseNFS_TOMESTADOCODIGO,'CLI_ESTADOCODIGO');
    Copiar(DM.TBNfseNFS_TOMFONE1,'CLI_FONE1');
    Copiar(DM.TBNfseNFS_TOMFONE2,'CLI_FONE2');
    Copiar(DM.TBNfseNFS_TOMIE,'CLI_IE');
    if Q.FieldByName('CLI_IM').AsInteger>0 then
    DM.TBNfseNFS_TOMIM.Value:=Q.FieldByName('CLI_IM').AsInteger else
    DM.TBNfseNFS_TOMIM.Clear;
    Copiar(DM.TBNfseNFS_TOMNOME,'CLI_NOME');
    Copiar(DM.TBNfseNFS_TOMNUMERO,'CLI_NUMERO');
    Copiar(DM.TBNfseNFS_TOMPAIS,'CLI_PAIS');
    Copiar(DM.TBNfseNFS_TOMPAISCODIGO,'CLI_PAISCODIGO');
    Copiar(DM.TBNfseNFS_TOMSITE,'CLI_SITE');
    Copiar(DM.TBNfseNFS_TOMTIPOPESSOA,'CLI_TIPOPESSOA');
  finally
    Q.Free;
  end;
end;

procedure ConferirCondicao(DM: TDMFirenet);
//DBEdit30Exit do FormNfse: a condicao tem de existir e somar 100% nas parcelas.
var Q: TFDQuery;
begin
  if DM.TBNfseNFS_CONDICAO.IsNull then Exit;
  Q:=TFDQuery.Create(nil);
  try
    Q.Connection:=DM.FDConnection1;
    Q.SQL.Text:='select CPG_TOTALPORCENTAGEM from CONDICOES where CPG_CODIGO=:condicao';
    Q.ParamByName('condicao').AsInteger:=DM.TBNfseNFS_CONDICAO.Value;
    Q.Open;
    if Q.IsEmpty then
    raise Exception.Create('Condição de pagamento não encontrada.');
    if Q.FieldByName('CPG_TOTALPORCENTAGEM').AsExtended<>100 then
    raise Exception.Create('A condição de pagamento selecionada não está configurada corretamente.'+#13#10+'Verifique a configuração das parcelas.');
  finally
    Q.Free;
  end;
end;

procedure LerCampos(DM: TDMFirenet; Req: THorseRequest; Inserindo: Boolean);
//campos da capa editaveis no Angus. Combos com Trim (o San tiraria virgulas e parenteses); na inclusao, combo vazio mantem o padrao do
//TBNfseAfterInsert. Textos livres com San(...,0).

  function Texto(const Campo: String): String;
  begin
    Result:=Trim(Req.ContentFields.Field(Campo).AsString);
  end;

  procedure Combo(F: TField; const Campo: String);
  begin
    if Texto(Campo)<>'' then F.AsString:=Texto(Campo) else
    if not Inserindo then F.Clear;
  end;

  procedure Inteiro(F: TField; const Campo: String);
  var Valor: Integer;
  begin
    Valor:=Req.ContentFields.Field(Campo).AsInteger;
    if Valor<>0 then F.AsInteger:=Valor else F.Clear;
  end;

  procedure Valor(F: TField; const Campo: String);
  begin
    F.AsExtended:=Req.ContentFields.Field(Campo).AsFloat;
  end;

begin
  if Texto('NFS_DTEMISSAO')<>'' then SetData(DM.TBNfseNFS_DTEMISSAO,Texto('NFS_DTEMISSAO'));
  if DM.TBNfseNFS_DTEMISSAO.IsNull then DM.TBNfseNFS_DTEMISSAO.Value:=Date;
  DM.TBNfseNFS_CLIENTE.Value:=Req.ContentFields.Field('NFS_CLIENTE').AsInteger;
  Inteiro(DM.TBNfseNFS_VENDEDOR,'NFS_VENDEDOR');
  Inteiro(DM.TBNfseNFS_CONDICAO,'NFS_CONDICAO');
  Combo(DM.TBNfseNFS_FORMAPAGTO,'NFS_FORMAPAGTO');
  DM.TBNfseNFS_DIAPREFERENCIAL.Value:=Req.ContentFields.Field('NFS_DIAPREFERENCIAL').AsInteger;
  Combo(DM.TBNfseNFS_CSTISS,'NFS_CSTISS');
  Combo(DM.TBNfseNFS_RETENCAO,'NFS_RETENCAO');
  Combo(DM.TBNfseNFS_RETENCAORESP,'NFS_RETENCAORESP');
  Combo(DM.TBNfseNFS_FINALIDADE,'NFS_FINALIDADE');
  Combo(DM.TBNfseNFS_GOVERNAMENTAL,'NFS_GOVERNAMENTAL');
  if DM.TBNfseNFS_GOVERNAMENTAL.AsString='' then DM.TBNfseNFS_GOVERNAMENTAL.Value:='0 - NENHUM';
  Combo(DM.TBNfseNFS_GOVERNAMENTALOP,'NFS_GOVERNAMENTALOP');
  if DM.TBNfseNFS_GOVERNAMENTALOP.AsString='' then DM.TBNfseNFS_GOVERNAMENTALOP.Value:='0 - NENHUM';
  Valor(DM.TBNfseNFS_GOVERNAMENTALALIQRED,'NFS_GOVERNAMENTALALIQRED');
  DM.TBNfseNFS_OBSERVACOES.Value:=San(Req.ContentFields.Field('NFS_OBSERVACOES').AsString,0);
  DM.TBNfseNFS_INFOADICIONAIS.Value:=San(Req.ContentFields.Field('NFS_INFOADICIONAIS').AsString,0);
  Inteiro(DM.TBNfseNFS_OBRACODIGO,'NFS_OBRACODIGO');
  Inteiro(DM.TBNfseNFS_OBRAART,'NFS_OBRAART');
  DM.TBNfseNFS_INTERMEDIARIOCPFCNPJ.Value:=Copy(Texto('NFS_INTERMEDIARIOCPFCNPJ'),1,DM.TBNfseNFS_INTERMEDIARIOCPFCNPJ.Size);
  Inteiro(DM.TBNfseNFS_INTERMEDIARIOIM,'NFS_INTERMEDIARIOIM');
  DM.TBNfseNFS_INTERMEDIARIONOME.Value:=Copy(San(Req.ContentFields.Field('NFS_INTERMEDIARIONOME').AsString,0),1,DM.TBNfseNFS_INTERMEDIARIONOME.Size);
  //retencoes federais (aba Totais / Impostos do FormNfse): entram no valor liquido.
  Valor(DM.TBNfseNFS_VALORPIS,'NFS_VALORPIS');
  Valor(DM.TBNfseNFS_VALORCOFINS,'NFS_VALORCOFINS');
  Valor(DM.TBNfseNFS_VALORINSS,'NFS_VALORINSS');
  Valor(DM.TBNfseNFS_VALORIR,'NFS_VALORIR');
  Valor(DM.TBNfseNFS_VALORCSLL,'NFS_VALORCSLL');
  Valor(DM.TBNfseNFS_VALOROUTRASRET,'NFS_VALOROUTRASRET');
end;

procedure LerCamposItem(DM: TDMFirenet; Req: THorseRequest);
//campos do FormNfseItens editaveis no Angus. Os calculados (valor total, base e valor do ISS, tributos, IS, IBS/CBS e aliquotas
//efetivas) vem do TBNfseItensBeforePost (CalcularTotaisNFSeItens).

  function Texto(const Campo: String): String;
  begin
    Result:=Trim(Req.ContentFields.Field(Campo).AsString);
  end;

  procedure Inteiro(F: TField; const Campo: String);
  var Valor: Integer;
  begin
    Valor:=Req.ContentFields.Field(Campo).AsInteger;
    if Valor<>0 then F.AsInteger:=Valor else F.Clear;
  end;

  procedure Valor(F: TField; const Campo: String);
  begin
    F.AsExtended:=Req.ContentFields.Field(Campo).AsFloat;
  end;

begin
  Inteiro(DM.TBNfseItensNSI_PRODUTO,'NSI_PRODUTO');
  DM.TBNfseItensNSI_DESCRICAO.Value:=San(Req.ContentFields.Field('NSI_DESCRICAO').AsString,0);
  DM.TBNfseItensNSI_SERVICO.Value:=Copy(Texto('NSI_SERVICO'),1,DM.TBNfseItensNSI_SERVICO.Size);
  if Texto('NSI_NBS')<>'' then DM.TBNfseItensNSI_NBS.Value:=Copy(Texto('NSI_NBS'),1,DM.TBNfseItensNSI_NBS.Size) else DM.TBNfseItensNSI_NBS.Clear;
  Valor(DM.TBNfseItensNSI_ALIQUOTA,'NSI_ALIQUOTA');
  Valor(DM.TBNfseItensNSI_QUANTIDADE,'NSI_QUANTIDADE');
  Valor(DM.TBNfseItensNSI_VALORUNIT,'NSI_VALORUNIT');
  Valor(DM.TBNfseItensNSI_VALORDEDUCOES,'NSI_VALORDEDUCOES');
  Valor(DM.TBNfseItensNSI_VALORDESCCOND,'NSI_VALORDESCCOND');
  Valor(DM.TBNfseItensNSI_VALORDESCINCOND,'NSI_VALORDESCINCOND');
  if Texto('NSI_CIDADECODIGO')<>'' then
  begin
    DM.TBNfseItensNSI_CIDADECODIGO.Value:=Req.ContentFields.Field('NSI_CIDADECODIGO').AsInteger;
    DM.TBNfseItensNSI_CIDADE.Value:=Copy(San(Req.ContentFields.Field('NSI_CIDADE').AsString,0),1,DM.TBNfseItensNSI_CIDADE.Size);
  end;
  if Texto('NSI_PAIS')<>'' then DM.TBNfseItensNSI_PAIS.Value:=Req.ContentFields.Field('NSI_PAIS').AsInteger;
  if (Texto('NSI_PRESTADONOPAIS')='S') or (Texto('NSI_PRESTADONOPAIS')='N') then DM.TBNfseItensNSI_PRESTADONOPAIS.Value:=Texto('NSI_PRESTADONOPAIS');
  //reforma tributaria (aba IBS/CBS do FormNfseItens).
  Valor(DM.TBNfseItensNSI_ALIQIBSMUN,'NSI_ALIQIBSMUN');
  Valor(DM.TBNfseItensNSI_ALIQIBSMUNDIF,'NSI_ALIQIBSMUNDIF');
  Valor(DM.TBNfseItensNSI_ALIQIBSMUNRED,'NSI_ALIQIBSMUNRED');
  Valor(DM.TBNfseItensNSI_ALIQIBSUF,'NSI_ALIQIBSUF');
  Valor(DM.TBNfseItensNSI_ALIQIBSUFDIF,'NSI_ALIQIBSUFDIF');
  Valor(DM.TBNfseItensNSI_ALIQIBSUFRED,'NSI_ALIQIBSUFRED');
  Valor(DM.TBNfseItensNSI_ALIQCBS,'NSI_ALIQCBS');
  Valor(DM.TBNfseItensNSI_ALIQCBSDIF,'NSI_ALIQCBSDIF');
  Valor(DM.TBNfseItensNSI_ALIQCBSRED,'NSI_ALIQCBSRED');
  Valor(DM.TBNfseItensNSI_VALORIBSMUNDEV,'NSI_VALORIBSMUNDEV');
  Valor(DM.TBNfseItensNSI_VALORIBSUFDEV,'NSI_VALORIBSUFDEV');
  Valor(DM.TBNfseItensNSI_VALORCBSDEV,'NSI_VALORCBSDEV');
  Valor(DM.TBNfseItensNSI_ALIQIBSCREDPRES,'NSI_ALIQIBSCREDPRES');
  Valor(DM.TBNfseItensNSI_ALIQCBSCREDPRES,'NSI_ALIQCBSCREDPRES');
  Valor(DM.TBNfseItensNSI_VALORIBSCREDPRES,'NSI_VALORIBSCREDPRES');
  Valor(DM.TBNfseItensNSI_VALORIBSCREDPRESSUS,'NSI_VALORIBSCREDPRESSUS');
  Valor(DM.TBNfseItensNSI_VALORCBSCREDPRES,'NSI_VALORCBSCREDPRES');
  Valor(DM.TBNfseItensNSI_VALORCBSCREDPRESSUS,'NSI_VALORCBSCREDPRESSUS');
  DM.TBNfseItensNSI_IBSCREDITOPRES.Value:=Req.ContentFields.Field('NSI_IBSCREDITOPRES').AsInteger;
  DM.TBNfseItensNSI_CBSCREDITOPRES.Value:=Req.ContentFields.Field('NSI_CBSCREDITOPRES').AsInteger;
  DM.TBNfseItensNSI_CLASSTRIBIBSCBS.Value:=Copy(Texto('NSI_CLASSTRIBIBSCBS'),1,DM.TBNfseItensNSI_CLASSTRIBIBSCBS.Size);
  DM.TBNfseItensNSI_CSTIBSCBS.Value:=Copy(Texto('NSI_CSTIBSCBS'),1,DM.TBNfseItensNSI_CSTIBSCBS.Size);
  DM.TBNfseItensNSI_CLASSTRIBIS.Value:=Copy(Texto('NSI_CLASSTRIBIS'),1,DM.TBNfseItensNSI_CLASSTRIBIS.Size);
  DM.TBNfseItensNSI_CSTIS.Value:=Copy(Texto('NSI_CSTIS'),1,DM.TBNfseItensNSI_CSTIS.Size);
  Valor(DM.TBNfseItensNSI_ALIQIS,'NSI_ALIQIS');
  Valor(DM.TBNfseItensNSI_ALIQISESP,'NSI_ALIQISESP');

  //BitBtn1Click do FormNfseItens.
  if Trim(DM.TBNfseItensNSI_DESCRICAO.Value)='' then
  raise Exception.Create('Informe a descrição do serviço.');
  if DM.TBNfseItensNSI_QUANTIDADE.AsExtended<=0 then
  raise Exception.Create('A Quantidade não pode ser menor ou igual a zero.');
end;

end.
