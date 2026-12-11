//Atualizacoes:
//2026.12.11 - Criada: emissao da NFS-e pelo Angus (rota firenet/nfses), port do FormNfse do Firenet pelo ACBrNFSeX:
//             ConfigurarComponenteACBrNFSeX, AlimentarComponenteACBrNFSeX, EnviarNFSe1Click (op enviar), BuscarNFSe1Click com o
//             ConsultarStatusDpsBetha e o ExtrairXmlDoBase64Zipado (op consultar) e CancelarNota1Click (op cancelar).
unit NfseEmissao;

//##############################################################################
// Trocas em relacao ao Firenet:                                               //
// - certificado: o A1 da base da empresa (CERTIFICADOS, CarregarCertificado-  //
//   Empresa do Certificados), no lugar do PAR_ARQUIVOCERTIFICADO; o SSL e     //
//   OpenSSL + libxml2 (o mesmo do ACBrNFSeX1 do .dfm), sem os PAR_LIB*;       //
// - XMLs na pasta do Phill: PASTA_EMPRESAS\<EMP_CODIGO>\nfses\<ano>\<mes>\    //
//   (PastaDFe do NfeComum), no lugar do PAR_REPOSITORIONFSE, com os nomes do  //
//   Firenet (<codigo 10>-dps.xml e <chave>-NFSe.xml);                          //
// - schemas em <pasta do Phill.exe>\Schemas\NFSe (o MontarPathSchema junta o  //
//   provedor e a versao), no lugar do PAR_NFSESCHEMAS;                        //
// - o painel de retornos (Memo1) volta como LOG para o Angus;                //
// - a consulta da Betha (ConsultarStatusDpsBetha) usa o THTTPClient (WinHTTP),//
//   sem o Indy, e le o XML do retorno sem o TXMLDocument (COM);              //
// - no cancelamento, o retorno da prefeitura e gravado antes do estorno: se  //
//   o estorno falhar, um novo cancelar so refaz o estorno.                   //
// Envio: AlimentarComponenteACBrNFSeX (o que o Firenet usa); o _RTC (reforma //
// tributaria) esta comentado no EnviarNFSe1Click do Firenet e nao foi        //
// portado. Corrigido: o telefone do prestador (Fone) nao era preenchido.      //
//##############################################################################

interface

uses System.SysUtils, System.Classes, System.JSON, Horse, DataModFirenet;

function Enviar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function Consultar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
function Cancelar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;

implementation
uses System.IOUtils, System.NetEncoding, System.ZLib, System.RegularExpressions, System.Net.HttpClient, System.Net.URLClient,
     Data.DB, blcksock,
     ACBrBase, ACBrDFe, ACBrDFeSSL, ACBrDFe.Conversao, pcnConversao,
     ACBrNFSeX, ACBrNFSeXConversao, ACBrNFSeXWebservicesResponse, ACBrNFSeXWebserviceBase,
     Main, Funcoes, NfeComum, Certificados, NfseFinalizacao, Firenet.Nfses;

const
  PrefixLog='NFSE.EMISSAO: ';
  Separador='============================================================================';

type
  TDPSStatusResposta = record
    StatusProcessamento: String;
    DataHoraRecebimento: String;
    Protocolo          : String;
    IdDps              : String;
    ChaveAcesso        : String;
    NumeroDps          : String;
    SerieDps           : String;
    NumeroNotaFiscal   : String;
    LinkPdf            : String;
  end;

//###### AUXILIARES #######

function Zeros10(Codigo: Integer): String;
begin
  Result:=Format('%.10d',[Codigo]);
end;

procedure SalvarTexto(const Arquivo, Texto: String);
//grava em UTF-8, sem BOM (os XMLs ja trazem o encoding="UTF-8").
begin
  TFile.WriteAllBytes(Arquivo,TEncoding.UTF8.GetBytes(Texto));
end;

function PastaNfse(DM: TDMFirenet; const Empresa: String): String;
//pasta dos XMLs da NFS-e no mes da emissao; cria se nao existir (EnviarNFSe1Click do Firenet).
begin
  Result:=PastaDFe(Empresa,'nfses',DM.TBNfseNFS_DTEMISSAO.Value);
  if not ForceDirectories(Result) then
  raise Exception.Create('Não foi possível criar subpastas para gravação do arquivo.');
end;

procedure ListarEventos(Log: TStrings; const Titulo: String; Lista: TNFSeEventoCollection);
//ListaDeErros/ListaDeAlertas do ChecarResposta do Firenet.
var I: Integer;
begin
  if Lista.Count=0 then Exit;
  Log.Add(' ');
  Log.Add(Titulo);
  for I:=0 to Lista.Count-1 do
  begin
    Log.Add('Código.....: '+Lista[I].Codigo);
    Log.Add('Mensagem...: '+Lista[I].Descricao);
    Log.Add('Correção...: '+Lista[I].Correcao);
    Log.Add('----------------------------------------------------------------------------');
  end;
end;

procedure CabecalhoLog(NFSe: TACBrNFSeX; Log: TStrings);
//inicio do ChecarResposta do Firenet.
begin
  Log.Add('Ambiente.: '+TpAmbToStr(NFSe.Configuracoes.WebServices.Ambiente));
  Log.Add('Cidade...: '+NFSe.Configuracoes.Geral.xMunicipio+'/'+NFSe.Configuracoes.Geral.xUF);
  Log.Add('Provedor.: '+NFSe.Configuracoes.Geral.xProvedor+' Versão: '+VersaoNFSeToStr(NFSe.Configuracoes.Geral.Versao));
  Log.Add('Data/Hora: '+FormatDateTime('dd"/"mm"/"yyyy hh":"nn":"ss',Now));
  Log.Add('');
end;

procedure ConfigurarNFSe(DM: TDMFirenet; NFSe: TACBrNFSeX; const Pasta: String);
//ConfigurarComponenteACBrNFSeX do FormNfse do Firenet (com as propriedades do ACBrNFSeX1 do .dfm).
var OK: Boolean;
begin
  DM.AbrirEmpresaParametros;

  {$REGION 'Certificado e SSL'}
  NFSe.Configuracoes.WebServices.SSLType:=LT_TLSv1_2; //TSSLType(5) do Firenet.
  CarregarCertificadoEmpresa(DM,NFSe); //certificado A1 da base e SSL OpenSSL + libxml2.
  NFSe.SSL.SSLType:=LT_TLSv1_2;
  {$ENDREGION}

  NFSe.Configuracoes.Arquivos.AdicionarLiteral    :=False;
  NFSe.Configuracoes.Arquivos.EmissaoPathNFSe     :=False;
  NFSe.Configuracoes.Arquivos.SepararPorMes       :=False;
  NFSe.Configuracoes.Arquivos.SepararPorCNPJ      :=False;
  NFSe.Configuracoes.Arquivos.PathCan             :=Pasta;
  NFSe.Configuracoes.Arquivos.PathSalvar          :=Pasta;
  NFSe.Configuracoes.Arquivos.PathGer             :=Pasta;
  NFSe.Configuracoes.Arquivos.PathNFSe            :=Pasta;
  NFSe.Configuracoes.Arquivos.PathRPS             :=Pasta;
  NFSe.Configuracoes.Arquivos.PathSchemas         :=ExtractFilePath(ParamStr(0))+'Schemas\NFSe';
  NFSe.Configuracoes.Arquivos.NomeLongoNFSe       :=True;
  NFSe.Configuracoes.Arquivos.Salvar              :=False;

  NFSe.Configuracoes.Geral.CNPJPrefeitura         :=Digitos(DM.TBEmpresaEMP_CNPJPREFEITURA.Value);
  NFSe.Configuracoes.Geral.ConsultaAposCancelar   :=False;
  NFSe.Configuracoes.Geral.ConsultaLoteAposEnvio  :=False;
  NFSe.Configuracoes.Geral.ExibirErroSchema       :=True;
  NFSe.Configuracoes.Geral.FormaEmissao           :=teNormal;
  NFSe.Configuracoes.Geral.FormatoAlerta          :='TAG:%TAGNIVEL% ID:%ID%/%TAG%(%DESCRICAO%) - %MSG%.';
  NFSe.Configuracoes.Geral.FormatoDiscriminacao   :=TFormatoDiscriminacao(0); //nenhum.
  NFSe.Configuracoes.Geral.LayoutNFSe             :=TLayoutNFSe.lnfsProvedor;
  NFSe.Configuracoes.Geral.Provedor               :=StrToProvedor(DM.TBParametrosPAR_NFSEPROVEDOR.Value);
  NFSe.Configuracoes.Geral.RetirarAcentos         :=True;
  NFSe.Configuracoes.Geral.MontarPathSchema       :=True; //monta apos o PathSchemas conforme o provedor. ex: \betha\v100\
  NFSe.Configuracoes.Geral.Salvar                 :=False;
  NFSe.Configuracoes.Geral.Versao                 :=StrToVersaoNFSe(OK,DM.TBParametrosPAR_NFSEVERSAO.Value);
  NFSe.Configuracoes.Geral.Assinaturas            :=taAssinar; //do ACBrNFSeX1 do .dfm.

  NFSe.Configuracoes.Geral.Emitente.CNPJ          :=Digitos(DM.TBEmpresaEMP_CNPJ.Value);
  NFSe.Configuracoes.Geral.Emitente.InscMun       :='';
  if (DM.TBEmpresaEMP_IMINFORMAR.Value='EM AMBAS') or (DM.TBEmpresaEMP_IMINFORMAR.Value='NA NFSE') then
  NFSe.Configuracoes.Geral.Emitente.InscMun       :=Digitos(DM.TBEmpresaEMP_IM.Value);
  NFSe.Configuracoes.Geral.Emitente.RazSocial     :=DM.TBEmpresaEMP_NOME.Value;
  NFSe.Configuracoes.Geral.Emitente.WSChaveAcesso :='';
  NFSe.Configuracoes.Geral.Emitente.WSChaveAutoriz:='';
  NFSe.Configuracoes.Geral.Emitente.WSFraseSecr   :='';
  NFSe.Configuracoes.Geral.Emitente.WSSenha       :='';
  NFSe.Configuracoes.Geral.Emitente.WSUser        :='';

  NFSe.Configuracoes.Geral.Emitente.DadosEmitente.Bairro           :=DM.TBEmpresaEMP_BAIRRO.Value;
  NFSe.Configuracoes.Geral.Emitente.DadosEmitente.CEP              :=Digitos(DM.TBEmpresaEMP_CEP.Value);
  NFSe.Configuracoes.Geral.Emitente.DadosEmitente.CodigoMunicipio  :=DM.TBEmpresaEMP_CIDADECODIGO.AsString;
  NFSe.Configuracoes.Geral.Emitente.DadosEmitente.Complemento      :='';
  NFSe.Configuracoes.Geral.Emitente.DadosEmitente.Email            :=DM.TBEmpresaEMP_EMAIL.Value;
  NFSe.Configuracoes.Geral.Emitente.DadosEmitente.Endereco         :=DM.TBEmpresaEMP_ENDERECO.Value;
  NFSe.Configuracoes.Geral.Emitente.DadosEmitente.InscricaoEstadual:=Digitos(DM.TBEmpresaEMP_IE.Value);
  NFSe.Configuracoes.Geral.Emitente.DadosEmitente.Municipio        :=DM.TBEmpresaEMP_CIDADE.Value;
  NFSe.Configuracoes.Geral.Emitente.DadosEmitente.NomeFantasia     :=DM.TBEmpresaEMP_NOMEFANTASIA.Value;
  NFSe.Configuracoes.Geral.Emitente.DadosEmitente.Numero           :=DM.TBEmpresaEMP_NUMERO.Value;
  NFSe.Configuracoes.Geral.Emitente.DadosEmitente.Telefone         :=Digitos(DM.TBEmpresaEMP_FONE1.Value);
  NFSe.Configuracoes.Geral.Emitente.DadosEmitente.UF               :=DM.TBEmpresaEMP_ESTADO.Value;

  NFSe.Configuracoes.WebServices.AguardarConsultaRet     :=0;
  NFSe.Configuracoes.WebServices.AjustaAguardaConsultaRet:=False;
  NFSe.Configuracoes.WebServices.Ambiente                :=pcnConversao.StrToTpAmb(OK,Copy(Trim(DM.TBParametrosPAR_TIPOAMBIENTENFSE.Value),1,1));
  NFSe.Configuracoes.WebServices.IntervaloTentativas     :=0;
  NFSe.Configuracoes.WebServices.ProxyHost               :='';
  NFSe.Configuracoes.WebServices.ProxyPort               :='';
  NFSe.Configuracoes.WebServices.ProxyUser               :='';
  NFSe.Configuracoes.WebServices.ProxyPass               :='';
  NFSe.Configuracoes.WebServices.QuebradeLinha           :=';';
  NFSe.Configuracoes.WebServices.Salvar                  :=False;
  NFSe.Configuracoes.WebServices.Tentativas              :=5;
  if DM.TBParametrosPAR_NFSETIMEOUT.Value>0 then
  NFSe.Configuracoes.WebServices.TimeOut                 :=DM.TBParametrosPAR_NFSETIMEOUT.Value else
  NFSe.Configuracoes.WebServices.TimeOut                 :=30000;
  NFSe.Configuracoes.WebServices.UF                      :=DM.TBEmpresaEMP_ESTADO.Value;
  NFSe.Configuracoes.WebServices.Visualizar              :=False;

  if DM.TBParametrosPAR_PROXY.Value='S' then
  begin
    NFSe.Configuracoes.WebServices.ProxyHost:=DM.TBParametrosPAR_PROXYENDERECO.Value;
    NFSe.Configuracoes.WebServices.ProxyPort:=IntToStr(DM.TBParametrosPAR_PROXYPORTA.Value);
    NFSe.Configuracoes.WebServices.ProxyUser:=DM.TBParametrosPAR_PROXYUSER.Value;
    NFSe.Configuracoes.WebServices.ProxyPass:=DM.TBParametrosPAR_PROXYPASSWORD.Value;
  end;

  //A propriedade CodigoMunicipio tem que ser a ultima a receber o seu valor, pois ela se utiliza das demais configuracoes.
  try
    NFSe.Configuracoes.Geral.CodigoMunicipio:=DM.TBEmpresaEMP_CIDADECODIGO.Value;
  except on E: Exception do
    raise Exception.Create('Erro ao configurar o componente da NFS-e: '+E.Message);
  end;
end;

procedure AlimentarNFSe(DM: TDMFirenet; NFSe: TACBrNFSeX);
//AlimentarComponenteACBrNFSeX do FormNfse do Firenet. A TBNfse e a TBNfseItens (primeiro item: so um por nota) precisam estar abertas.
var Fone: String;
begin
  NFSe.NotasFiscais.NumeroLote:=IntToStr(DM.TBNfseNFS_LOTE.Value);

  with NFSe.NotasFiscais.New.NFSe do
  begin
    verAplic:='Runtime';
    Numero:=IntToStr(DM.TBNfseNFS_LOTE.Value);
    infNFSe.nDFSe:=IntToStr(GerarCodigoNFSe(DM.TBNfseNFS_LOTE.Value, 9));
    IdentificacaoRps.Numero:=DM.TBNfseNFS_LOTE.Value.ToString;
    IdentificacaoRps.Serie:=DM.TBNfseNFS_SERIE.Value;
    IdentificacaoRps.Tipo:=trRPS; //TnfseTipoRPS = (trRPS, trNFConjugada, trCupom);
    Competencia:=DM.TBNfseNFS_DTEMISSAO.Value;
    DataEmissao:=DM.TBNfseNFS_DTEMISSAO.Value;
    DataEmissaoRPS:=DM.TBNfseNFS_DTEMISSAO.Value;

    TipoRecolhimento:='1'; // Provedor CTAConsult, Governa

    //Situacao: tp tributada no prestador, tt tributada no tomador, is isenta, im imune, nt nao tributada.
    SituacaoTrib:=tsTributadaNoPrestador;

    NaturezaOperacao:=no1;

    if DM.TBEmpresaEMP_ENQUADRAMENTOISS2.Value='0 - NENHUM'                                     then RegimeEspecialTributacao:=retNenhum else
    if DM.TBEmpresaEMP_ENQUADRAMENTOISS2.Value='1 - MICROEMPRESA MUNICIPAL'                     then RegimeEspecialTributacao:=retMicroempresaMunicipal else
    if DM.TBEmpresaEMP_ENQUADRAMENTOISS2.Value='2 - ESTIMATIVA'                                 then RegimeEspecialTributacao:=retEstimativa else
    if DM.TBEmpresaEMP_ENQUADRAMENTOISS2.Value='3 - SOCIEDADE DE PROFISSIONAIS'                 then RegimeEspecialTributacao:=retSociedadeProfissionais else
    if DM.TBEmpresaEMP_ENQUADRAMENTOISS2.Value='4 - COOPERATIVA'                                then RegimeEspecialTributacao:=retCooperativa else
    if DM.TBEmpresaEMP_ENQUADRAMENTOISS2.Value='5 - MICROEMPRESARIO INDIVIDUAL'                 then RegimeEspecialTributacao:=retMicroempresarioIndividual else
    if DM.TBEmpresaEMP_ENQUADRAMENTOISS2.Value='6 - MICROEMPRESARIO E EMPRESA DE PEQUENO PORTE' then RegimeEspecialTributacao:=retMicroempresarioEmpresaPP;

    if DM.TBEmpresaEMP_ENQUADRAMENTO.Value='1 - SIMPLES NACIONAL' then
    begin
      OptanteSimplesNacional:=snSim;
      OptanteSN:=osnOptanteMEEPP;
    end else
    begin
      OptanteSimplesNacional:=snNao;
      OptanteSN:=osnNaoOptante;
    end;
    if DM.TBEmpresaEMP_ENQUADRAMENTO.Value='4 - MICRO EMPREENDEDOR INDIVIDUAL' then
    OptanteSN:=osnOptanteMEI;

    IncentivadorCultural:=snNao;

    case StrToIntDef(Copy(DM.TBEmpresaEMP_REGIMEAPURACAOISS.Value,1,1),0) of
      1: RegimeApuracaoSN:=raFederaisMunicipalpeloSN; //tag <regApTribSN> curitiba
      2: RegimeApuracaoSN:=raFederaisSN;              //tag <regApTribSN> jaragua
      3: RegimeApuracaoSN:=raFederaisMunicipalforaSN; //tag <regApTribSN> curitiba
    end;

    //snSim = ambiente de producao, snNao = homologacao.
    if Copy(Trim(DM.TBParametrosPAR_TIPOAMBIENTENFSE.Value),1,1)='1' then
    Producao:=snSim else
    Producao:=snNao;

    StatusRps:=srNormal;

    {$REGION 'Dados do Servico'}
    Servico.CodigoCnae:=Digitos(DM.TBEmpresaEMP_CNAE.Value);
    Servico.CodigoMunicipio:=IntToStr(DM.TBNfseItensNSI_CIDADECODIGO.Value);
    Servico.CodigoTributacaoMunicipio:='';

    if DM.TBNfseNFS_CSTISS.Value='4 - EXPORTACAO' then
    Servico.CodigoPais:=DM.TBNfseItensNSI_PAIS.Value; //1058=Brasil

    Servico.Discriminacao:=DM.TBNfseItensNSI_DESCRICAO.Value;
    Servico.MunicipioIncidencia:=DM.TBNfseItensNSI_CIDADECODIGO.Value;

    Servico.ResponsavelRetencao:=rtPrestador; //padrao
    if DM.TBNfseNFS_RETENCAORESP.Value='0 - TOMADOR'       then Servico.ResponsavelRetencao:=rtTomador else
    if DM.TBNfseNFS_RETENCAORESP.Value='1 - PRESTADOR'     then Servico.ResponsavelRetencao:=rtPrestador else
    if DM.TBNfseNFS_RETENCAORESP.Value='2 - INTERMEDIARIO' then Servico.ResponsavelRetencao:=rtIntermediario else
    if DM.TBNfseNFS_RETENCAORESP.Value='3 - NENHUM'        then Servico.ResponsavelRetencao:=rtNenhum;

    Servico.Valores.Aliquota:=DM.TBNfseItensNSI_ALIQUOTA.AsExtended;
    Servico.Valores.BaseCalculo:=DM.TBNfseNFS_BASEISS.AsExtended;
    Servico.Valores.DescontoIncondicionado:=DM.TBNfseNFS_TOTALDESCINCOND.AsExtended;
    Servico.Valores.DescontoCondicionado:=DM.TBNfseNFS_TOTALDESCCOND.AsExtended;
    Servico.Valores.OutrasRetencoes:=DM.TBNfseNFS_VALOROUTRASRET.AsExtended;
    Servico.Valores.tribMun.pAliq:=DM.TBNfseItensNSI_ALIQUOTA.AsExtended;
    Servico.Valores.ValorCofins:=DM.TBNfseNFS_VALORCOFINS.AsExtended;
    Servico.Valores.ValorCsll:=DM.TBNfseNFS_VALORCSLL.AsExtended;
    Servico.Valores.ValorDeducoes:=DM.TBNfseNFS_TOTALDEDUCOES.AsExtended;
    Servico.Valores.ValorInss:=DM.TBNfseNFS_VALORINSS.AsExtended;
    Servico.Valores.ValorIr:=DM.TBNfseNFS_VALORIR.AsExtended;
    Servico.Valores.ValorIss:=DM.TBNfseNFS_TOTALISS.AsExtended;
    Servico.Valores.ValorPis:=DM.TBNfseNFS_VALORPIS.AsExtended;
    Servico.Valores.ValorLiquidoNfse:=DM.TBNfseNFS_VALORLIQUIDO.AsExtended;
    Servico.Valores.ValorServicos:=DM.TBNfseNFS_TOTALSERVICOS.AsExtended;

    Servico.Valores.totTrib.vTotTribFed:=0.001;
    Servico.Valores.totTrib.vTotTribEst:=0.001;
    Servico.Valores.totTrib.vTotTribMun:=0.001;
    Servico.Valores.totTrib.indTotTrib:=TindTotTrib.indNao;

    //Tipo de retencao do ISSQN: stNormal (nao retido), stRetencao, stSubstituicao.
    if DM.TBNfseNFS_RETENCAO.Value='N - NORMAL'                  then Servico.Valores.IssRetido:=stNormal else
    if DM.TBNfseNFS_RETENCAO.Value='R - RETENCAO'                then Servico.Valores.IssRetido:=stRetencao else
    if DM.TBNfseNFS_RETENCAO.Value='S - SUBSTITUICAO TRIBUTARIA' then Servico.Valores.IssRetido:=stSubstituicao;
    Servico.Valores.ValorIssRetido:=DM.TBNfseNFS_VALORISSRETIDO.AsExtended;

    if Copy(DM.TBNfseItensNSI_SERVICO.Value,1,1)='0' then
    Servico.ItemListaServico:=Digitos(Copy(DM.TBNfseItensNSI_SERVICO.Value,2,10)) else
    Servico.ItemListaServico:=Digitos(DM.TBNfseItensNSI_SERVICO.Value);

    Servico.CodigoNBS:=Digitos(DM.TBNfseItensNSI_NBS.Value);

    if DM.TBNfseNFS_CSTISS.Value='1 - TRIBUTACAO NO MUNICIPIO'                         then Servico.ExigibilidadeISS:=exiExigivel;
    if DM.TBNfseNFS_CSTISS.Value='2 - TRIBUTACAO FORA DO MUNICIPIO'                    then Servico.ExigibilidadeISS:=exiNaoIncidencia;
    if DM.TBNfseNFS_CSTISS.Value='3 - ISENCAO'                                         then Servico.ExigibilidadeISS:=exiIsencao;
    if DM.TBNfseNFS_CSTISS.Value='4 - EXPORTACAO'                                      then Servico.ExigibilidadeISS:=exiExportacao;
    if DM.TBNfseNFS_CSTISS.Value='5 - IMUNE'                                           then Servico.ExigibilidadeISS:=exiImunidade;
    if DM.TBNfseNFS_CSTISS.Value='6 - EXIGIBILIDADE SUSPENSA POR DECISAO JUDICIAL'     then Servico.ExigibilidadeISS:=exiSuspensaDecisaoJudicial;
    if DM.TBNfseNFS_CSTISS.Value='7 - EXIGIBILIDADE SUSPENSA POR PROC. ADMINISTRATIVO' then Servico.ExigibilidadeISS:=exiSuspensaProcessoAdministrativo;
    if DM.TBNfseNFS_CSTISS.Value='8 - ISS FIXO'                                        then Servico.ExigibilidadeISS:=exiISSFixo;
    {$ENDREGION}

    {$REGION 'Dados do Prestador'}
    Fone:=Digitos(DM.TBEmpresaEMP_FONE1.Value);
    Prestador.Contato.DDD:=Copy(Fone,1,2); //so o DDD.
    Prestador.Contato.Email:=DM.TBEmpresaEMP_EMAIL.Value;
    Prestador.Contato.Telefone:=Fone;
    Prestador.Endereco.Bairro:=DM.TBEmpresaEMP_BAIRRO.Value;
    Prestador.Endereco.CEP:=Digitos(DM.TBEmpresaEMP_CEP.Value);
    Prestador.Endereco.CodigoMunicipio:=IntToStr(DM.TBEmpresaEMP_CIDADECODIGO.Value);
    Prestador.Endereco.CodigoPais:=1058;
    Prestador.Endereco.Numero:=DM.TBEmpresaEMP_NUMERO.Value;
    Prestador.Endereco.UF:=DM.TBEmpresaEMP_ESTADO.Value;
    Prestador.Endereco.xMunicipio:=DM.TBEmpresaEMP_CIDADE.Value;
    Prestador.Endereco.xPais:='BRASIL';
    Prestador.IdentificacaoPrestador.Cnpj:=Digitos(DM.TBEmpresaEMP_CNPJ.Value);
    Prestador.IdentificacaoPrestador.InscricaoMunicipal:='';
    if (DM.TBEmpresaEMP_IMINFORMAR.Value='EM AMBAS') or (DM.TBEmpresaEMP_IMINFORMAR.Value='NA NFSE') then
    Prestador.IdentificacaoPrestador.InscricaoMunicipal:=Digitos(DM.TBEmpresaEMP_IM.Value);
    Prestador.RazaoSocial:=DM.TBEmpresaEMP_NOME.Value;
    Prestador.NomeFantasia:=DM.TBEmpresaEMP_NOMEFANTASIA.Value;
    {$ENDREGION}

    {$REGION 'Dados do Tomador'}
    Tomador.AtualizaTomador := snNao;
    Tomador.TomadorExterior := snNao;

    if DM.TBNfseNFS_TOMTIPOPESSOA.Value='J' then
    Tomador.IdentificacaoTomador.CpfCnpj:=Digitos(DM.TBNfseNFS_TOMCNPJ.Value) else
    Tomador.IdentificacaoTomador.CpfCnpj:=Digitos(DM.TBNfseNFS_TOMCPF.Value);
    Tomador.IdentificacaoTomador.InscricaoEstadual:=Digitos(DM.TBNfseNFS_TOMIE.Value);
    if DM.TBNfseNFS_TOMIM.Value > 0 then
    Tomador.IdentificacaoTomador.InscricaoMunicipal:=IntToStr(DM.TBNfseNFS_TOMIM.Value) else
    Tomador.IdentificacaoTomador.InscricaoMunicipal:='';
    Tomador.IdentificacaoTomador.Nif:='';
    Tomador.IdentificacaoTomador.cNaoNIF:=tnnDispensado;

    Tomador.Contato.Email:=DM.TBNfseNFS_TOMEMAIL.Value;
    Tomador.Contato.Telefone:=Digitos(DM.TBNfseNFS_TOMFONE1.Value);
    Tomador.Endereco.Bairro:=DM.TBNfseNFS_TOMBAIRRO.Value;
    Tomador.Endereco.CEP:=Digitos(DM.TBNfseNFS_TOMCEP.Value);
    Tomador.Endereco.CodigoMunicipio:=IntToStr(DM.TBNfseNFS_TOMCIDADECODIGO.Value);
    Tomador.Endereco.CodigoPais:=1058; // Brasil
    Tomador.Endereco.Complemento:=DM.TBNfseNFS_TOMCOMPLEMENTO.Value;
    Tomador.Endereco.Endereco:=DM.TBNfseNFS_TOMENDERECO.Value;
    Tomador.Endereco.EnderecoInformado:=TnfseSimNaoOpc.snoSim;
    Tomador.Endereco.Numero:=DM.TBNfseNFS_TOMNUMERO.Value;
    Tomador.Endereco.TipoBairro:='BAIRRO';
    Tomador.Endereco.TipoLogradouro:='RUA';
    Tomador.Endereco.UF:=DM.TBNfseNFS_TOMESTADO.Value;
    Tomador.Endereco.xMunicipio:=DM.TBNfseNFS_TOMCIDADE.Value;
    Tomador.Endereco.xPais:='BRASIL';
    Tomador.RazaoSocial:=DM.TBNfseNFS_TOMNOME.Value;
    {$ENDREGION}

    //Usado quando houver um intermediario na prestacao do servico.
    Intermediario.RazaoSocial:=DM.TBNfseNFS_INTERMEDIARIONOME.Value;
    Intermediario.Identificacao.CpfCnpj:=Digitos(DM.TBNfseNFS_INTERMEDIARIOCPFCNPJ.Value);
    Intermediario.Identificacao.InscricaoMunicipal:=IntToStr(DM.TBNfseNFS_INTERMEDIARIOIM.Value);
  end;
end;

function RetornoComLog(DM: TDMFirenet; Log: TStrings; const Extras: array of String): TJSONObject;
//{LOG, NFSE (a nota com os itens), e os pares Extras (nome, valor, ...)}.
var
  Dados: TJSONObject;
  I: Integer;
begin
  Dados:=TJSONObject.Create;
  Dados.AddPair('LOG',Log.Text);
  I:=0;
  while I<High(Extras) do
  begin
    Dados.AddPair(Extras[I],Extras[I+1]);
    Inc(I,2);
  end;
  Dados.AddPair('NFSE',RegistroNfse(DM));
  Result:=RetornoOK(Dados);
end;

//###### ENVIO #######

function Enviar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op enviar (EnviarNFSe1Click): NFS_CODIGO. Gera a DPS, envia (Emitir unitario, padrao nacional), grava o recibo e, autorizada, o numero,
//a chave, o link e o XML da NFS-e, e finaliza a nota (FinalizarNota(False) do Firenet). Devolve {LOG, AUTORIZADA (S/N), NFSE}.
var
  NFSe: TACBrNFSeX;
  Log: TStringList;
  NFS_CODIGO: Integer;
  Pasta, Arquivo, NumeroNota: String;
  Autorizada: Boolean;
begin
  NFSe:=nil;
  Log:=TStringList.Create;
  try
    try
      NFS_CODIGO:=SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString);
      FormMain.Logar(PrefixLog+'(enviar) '+NFS_CODIGO.ToString+' por '+ApelidoUsuario(Req));

      {$REGION 'CHECAGENS INICIAIS'}
      AbrirNfse(DM,NFS_CODIGO);
      AbrirItens(DM);
      if DM.TBNfseItens.IsEmpty then raise Exception.Create('Esta NFS-e não contém itens.');
      if DM.TBNfseNFS_STATUS.Value='F' then raise Exception.Create('NFS-e já finalizada.');
      if DM.TBNfseNFS_STATUS.Value='I' then raise Exception.Create('NFS-e já inutilizada.');
      if DM.TBNfseNFS_STATUS.Value='C' then raise Exception.Create('NFS-e cancelada.');
      if Trim(DM.TBNfseNFS_PROTOCOLO.Value)<>'' then raise Exception.Create('NFS-e já autorizada para uso. Impossível realizar novo envio.');
      Pasta:=PastaNfse(DM,Empresa);
      {$ENDREGION}

      Log.Add('Enviar NFS-e...');
      NFSe:=TACBrNFSeX.Create(nil);
      ConfigurarNFSe(DM,NFSe,Pasta);
      NFSe.NotasFiscais.Clear;
      AlimentarNFSe(DM,NFSe);

      //salva o xml que sera enviado.
      SalvarTexto(Pasta+Zeros10(NFS_CODIGO)+'-dps.xml',NFSe.NotasFiscais.Items[0].GerarXML);

      NFSe.Emitir(DM.TBNfseNFS_LOTE.Value.ToString,meUnitario,False); //no padrao nacional o envio e sempre unitario.

      {$REGION 'ChecarResposta(tmGerar)'}
      CabecalhoLog(NFSe,Log);
      Log.Add(Separador);
      Log.Add('Método Executado...: '+ModoEnvioToStr(NFSe.WebService.Emite.ModoEnvio));
      Log.Add(Separador);
      Log.Add('--- Parâmetros de Envio');
      Log.Add('Numero do Lote.....: '+NFSe.WebService.Emite.NumeroLote);
      Log.Add('--- Parâmetros de Retorno');
      Log.Add('Data de Envio......: '+FormatDateTime('dd"/"mm"/"yyyy',NFSe.WebService.Emite.Data));
      Log.Add('Numero do Protocolo: '+NFSe.WebService.Emite.Protocolo);
      Log.Add('Numero da Nota.....: '+NFSe.WebService.Emite.NumeroNota);
      Log.Add('Link...............: '+NFSe.WebService.Emite.Link);
      Log.Add('Código Verificação.: '+NFSe.WebService.Emite.CodigoVerificacao);
      Log.Add('Sucesso............: '+BoolToStr(NFSe.WebService.Emite.Sucesso,True));
      ListarEventos(Log,'Erro(s):',NFSe.WebService.Emite.Erros);
      ListarEventos(Log,'Alerta(s):',NFSe.WebService.Emite.Alertas);
      {$ENDREGION}

      AbrirNfse(DM,NFS_CODIGO);
      if NFSe.WebService.Emite.Protocolo<>'' then
      begin
        DM.TBNfse.Edit;
        DM.TBNfseNFS_RECIBO.Value:=Copy(NFSe.WebService.Emite.Protocolo,1,DM.TBNfseNFS_RECIBO.Size);
        DM.TBNfseNFS_RECIBODH.Value:=FormatDateTime('dd"/"mm"/"yyyy',NFSe.WebService.Emite.Data);
        DM.TBNfse.Post;
      end;

      Autorizada:=False;
      NumeroNota:=NFSe.WebService.Emite.NumeroNota; //para nfse nacional.
      if (NumeroNota<>'') and (NFSe.NotasFiscais.Count>0) and (NFSe.NotasFiscais.Items[0].XmlNfse<>'') then
      begin
        DM.TBNfse.Edit;
        DM.TBNfseNFS_CHAVEACESSO.Value:=Copy(NFSe.NotasFiscais.Items[0].NFSe.CodigoVerificacao,1,DM.TBNfseNFS_CHAVEACESSO.Size);
        DM.TBNfseNFS_CONSULTADA.Value:='F';
        DM.TBNfseNFS_LINK.Value:=Copy(NFSe.NotasFiscais.Items[0].NFSe.Link,1,DM.TBNfseNFS_LINK.Size);
        DM.TBNfseNFS_NUMERONOTA.Value:=StrToIntDef(NumeroNota,0);
        DM.TBNfseNFS_PROTOCOLO.Value:=Copy(NFSe.NotasFiscais.Items[0].NFSe.CodigoVerificacao,1,DM.TBNfseNFS_PROTOCOLO.Size);
        DM.TBNfseNFS_PROTOCOLODH.Value:=FormatDateTime('dd"/"mm"/"yyyy hh":"nn":"ss',NFSe.NotasFiscais.Items[0].NFSe.DataEmissao);
        DM.TBNfseNFS_VALORCREDITO.AsExtended:=NFSe.NotasFiscais.Items[0].NFSe.ValorCredito;
        DM.TBNfse.Post;

        //salva o arquivo da NFS-e.
        Arquivo:=Zeros10(NFS_CODIGO)+'-NFSe.xml';
        if Trim(DM.TBNfseNFS_CHAVEACESSO.Value)<>'' then
        Arquivo:=Trim(DM.TBNfseNFS_CHAVEACESSO.Value)+'-NFSe.xml';
        SalvarTexto(Pasta+Arquivo,NFSe.NotasFiscais.Items[0].XmlNfse);
        Autorizada:=True;

        //finaliza a nota, como o FinalizarNota(False) do Firenet. A nota ja esta autorizada: se a finalizacao falhar, fica para o botao
        //Finalizar.
        Log.Add('');
        try
          FinalizarNfse(DM,Req,Log);
        except on ex:Exception do
          begin
            Log.Add('A NFS-e foi autorizada, mas não foi finalizada: '+ex.Message);
            Log.Add('Corrija e use o botão Finalizar.');
            AbrirNfse(DM,NFS_CODIGO);
          end;
        end;
      end;

      FormMain.Logar(PrefixLog+'(enviar) '+NFS_CODIGO.ToString+': '+ift(Autorizada,'autorizada','nao autorizada'));
      if Autorizada then
      Result:=RetornoComLog(DM,Log,['AUTORIZADA','S']) else
      Result:=RetornoComLog(DM,Log,['AUTORIZADA','N']);
    except on ex:Exception do
      begin
        if DM.TBNfse.State in [dsEdit,dsInsert] then DM.TBNfse.Cancel;
        FormMain.Logar(PrefixLog+'(enviar) exception: '+ex.Message);
        if Log.Count>1 then
        Result:=RetornoErro(ex.Message+#13#10#13#10+Log.Text) else
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    NFSe.Free;
    Log.Free;
  end;
end;

//###### CONSULTA #######

function ConsultarStatusDpsBetha(const CNPJ, Cidade, Protocolo, Tipo: String): String;
//ConsultarStatusDpsBetha do FormNfse do Firenet (SOAP direto na Betha, a "rotina que funciona" de la). Pelo THTTPClient, sem o Indy.
var
  Cliente: THTTPClient;
  Corpo: TStringStream;
  Resposta: IHTTPResponse;
  XML: String;
begin
  XML:=
    '<?xml version="1.0" encoding="UTF-8"?>'+
    '<soapenv:Envelope xmlns:soapenv="http://schemas.xmlsoap.org/soap/envelope/" '+
    'xmlns:e="http://www.betha.com.br/e-nota-dps">'+
    '<soapenv:Header/>'+
    '<soapenv:Body>'+
    '<e:ConsultarStatusDpsEnvio>'+
    '<e:tpAmb>1</e:tpAmb>'+
    '<e:codigoIbge>'+Cidade+'</e:codigoIbge>'+
    '<e:cpfCnpjPrestador>'+Digitos(CNPJ)+'</e:cpfCnpjPrestador>'+
    '<e:protocolo>'+Protocolo+'</e:protocolo>'+
    '<e:tipoIntegracao>'+Tipo+'</e:tipoIntegracao>'+
    '</e:ConsultarStatusDpsEnvio>'+
    '</soapenv:Body>'+
    '</soapenv:Envelope>';

  Cliente:=THTTPClient.Create;
  Corpo:=TStringStream.Create(XML,TEncoding.UTF8);
  try
    Cliente.ConnectionTimeout:=30000;
    Cliente.ResponseTimeout:=60000;
    Cliente.ContentType:='text/xml; charset=utf-8';
    Resposta:=Cliente.Post('https://nota-eletronica.betha.cloud/dps/ws',Corpo,nil,
                           [TNetHeader.Create('SOAPAction','ConsultarStatusDpsEnvio')]);
    Result:=Resposta.ContentAsString(TEncoding.UTF8);
  finally
    Corpo.Free;
    Cliente.Free;
  end;
end;

function TagXML(const XML, Nome: String): String;
//conteudo da primeira tag <Nome> (com ou sem prefixo de namespace).
var M: TMatch;
begin
  M:=TRegEx.Match(XML,'<(?:\w+:)?'+Nome+'(?:\s[^>]*)?>(.*?)</(?:\w+:)?'+Nome+'>',[roSingleLine]);
  if M.Success then Result:=Trim(M.Groups[1].Value) else Result:='';
end;

function TratarDadosConsultaStatus(const XML: String): TDPSStatusResposta;
//TratarDadosConsultaStatus do Firenet, lendo as tags pelo texto (sem o TXMLDocument, que e COM).
begin
  Result.StatusProcessamento:=TagXML(XML,'statusProcessamento');
  Result.DataHoraRecebimento:=TagXML(XML,'dataHoraRecebimento');
  Result.Protocolo          :=TagXML(XML,'protocolo');
  Result.IdDps              :=TagXML(XML,'idDps');
  Result.ChaveAcesso        :=TagXML(XML,'chaveAcesso');
  Result.NumeroDps          :=TagXML(XML,'numeroDps');
  Result.SerieDps           :=TagXML(XML,'serieDps');
  Result.NumeroNotaFiscal   :=TagXML(XML,'numeroNotaFiscal');
  Result.LinkPdf            :=TagXML(XML,'linkPdf');
end;

procedure ExtrairXmlDoBase64Zipado(const RespostaJSON, NomeArquivo: String);
//ExtrairXmlDoBase64Zipado do Firenet: o retorno da consulta por chave e um JSON com o XML da NFS-e em GZip + base64 (nfseXmlGZipB64).
var
  JSONObject: TJSONObject;
  Base64Zipado: String;
  BytesZIP: TBytes;
  StreamZIP: TBytesStream;
  StreamXML: TBytesStream;
  Descompactado: TDecompressionStream;
begin
  JSONObject:=TJSONObject.ParseJSONValue(RespostaJSON) as TJSONObject;
  if not Assigned(JSONObject) then
  raise Exception.Create('Retorno da consulta inválido (nem XML, nem JSON).');
  try
    Base64Zipado:=JSONObject.GetValue<String>('nfseXmlGZipB64','');
    if Base64Zipado='' then
    raise Exception.Create('Campo nfseXmlGZipB64 não encontrado.');

    BytesZIP:=TNetEncoding.Base64.DecodeStringToBytes(Base64Zipado);
    if (Length(BytesZIP)<2) or (BytesZIP[0]<>$1F) or (BytesZIP[1]<>$8B) then
    raise Exception.Create('O conteúdo NÃO é GZip válido.');

    StreamZIP:=TBytesStream.Create(BytesZIP);
    StreamXML:=TBytesStream.Create;
    try
      StreamZIP.Position:=0;
      //31 = "window bits" para detectar o cabecalho GZip.
      Descompactado:=TDecompressionStream.Create(StreamZIP,31);
      try
        StreamXML.CopyFrom(Descompactado,0);
      finally
        Descompactado.Free;
      end;
      StreamXML.Position:=0;
      StreamXML.SaveToFile(NomeArquivo);
    finally
      StreamZIP.Free;
      StreamXML.Free;
    end;
  finally
    JSONObject.Free;
  end;
end;

function Consultar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op consultar (BuscarNFSe1Click): NFS_CODIGO. Consulta a DPS pelo recibo (ConsultarStatusDpsBetha), grava numero, protocolo, link, chave e
//Id da DPS e, com a chave, busca a NFS-e (ConsultarNFSePorChave) e grava o <chave>-NFSe.xml. Devolve {LOG, NFSE}.
var
  NFSe: TACBrNFSeX;
  Log: TStringList;
  NFS_CODIGO: Integer;
  Pasta, Arquivo, Retorno: String;
  Resp: TDPSStatusResposta;
begin
  NFSe:=nil;
  Log:=TStringList.Create;
  try
    try
      NFS_CODIGO:=SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString);
      FormMain.Logar(PrefixLog+'(consultar) '+NFS_CODIGO.ToString);

      {$REGION 'Checagens Iniciais'}
      AbrirNfse(DM,NFS_CODIGO);
      if DM.TBNfseNFS_STATUS.Value='F' then raise Exception.Create('NFS-e já finalizada.');
      if DM.TBNfseNFS_STATUS.Value='I' then raise Exception.Create('NFS-e já inutilizada.');
      if Trim(DM.TBNfseNFS_RECIBO.Value)='' then raise Exception.Create('NFS-e ainda não enviada. Sem recibo para buscar.');
      if DM.TBNfseNFS_NUMERONOTA.Value>0 then raise Exception.Create('NFS-e já autorizada. Proceda com a finalização da NFS-e.');
      Pasta:=PastaNfse(DM,Empresa);
      {$ENDREGION}

      Log.Add('Consultando DPS...');
      NFSe:=TACBrNFSeX.Create(nil);
      ConfigurarNFSe(DM,NFSe,Pasta);
      NFSe.NotasFiscais.Clear;

      Retorno:=ConsultarStatusDpsBetha(DM.TBEmpresaEMP_CNPJ.Value,DM.TBEmpresaEMP_CIDADECODIGO.AsString,Trim(DM.TBNfseNFS_RECIBO.Value),'EMISSAO');
      Resp:=TratarDadosConsultaStatus(Retorno);
      if (Resp.NumeroNotaFiscal<>'') and (DM.TBNfseNFS_NUMERONOTA.Value<=0) then
      begin
        DM.TBNfse.Edit;
        DM.TBNfseNFS_CHAVEACESSO.Value:=Copy(Resp.ChaveAcesso,1,DM.TBNfseNFS_CHAVEACESSO.Size);
        DM.TBNfseNFS_IDDPS.Value:=Copy(Resp.IdDps,1,DM.TBNfseNFS_IDDPS.Size);
        DM.TBNfseNFS_LINK.Value:=Copy(Resp.LinkPdf,1,DM.TBNfseNFS_LINK.Size);
        DM.TBNfseNFS_NUMERONOTA.Value:=StrToIntDef(Resp.NumeroNotaFiscal,0);
        DM.TBNfseNFS_PROTOCOLO.Value:=Copy(Resp.Protocolo,1,DM.TBNfseNFS_PROTOCOLO.Size);
        DM.TBNfseNFS_PROTOCOLODH.Value:=Copy(Resp.DataHoraRecebimento,1,DM.TBNfseNFS_PROTOCOLODH.Size);
        DM.TBNfse.Post;
      end;

      CabecalhoLog(NFSe,Log);
      Log.Add(Separador);
      Log.Add('Método Executado...: Consultar DPS');
      Log.Add(Separador);
      Log.Add('--- Parâmetros de Envio');
      Log.Add('Numero do Recibo...: '+DM.TBNfseNFS_RECIBO.Value);
      Log.Add('--- Parâmetros de Retorno');
      Log.Add('Data de Envio......: '+Resp.DataHoraRecebimento);
      Log.Add('Numero do Protocolo: '+Resp.Protocolo);
      Log.Add('Numero da Nota.....: '+Resp.NumeroNotaFiscal);
      Log.Add('Série..............: '+Resp.SerieDps);
      Log.Add('Link...............: '+Resp.LinkPdf);
      Log.Add('Chave de Acesso....: '+Resp.ChaveAcesso);
      Log.Add('ID DPS.............: '+Resp.IdDps);
      Log.Add('Status.............: '+Resp.StatusProcessamento);
      if Resp.NumeroNotaFiscal='' then
      begin
        Log.Add('');
        Log.Add('Retorno da prefeitura:');
        Log.Add(Copy(Retorno,1,4000));
      end;

      if Trim(DM.TBNfseNFS_CHAVEACESSO.Value)<>'' then
      begin
        Arquivo:=Trim(DM.TBNfseNFS_CHAVEACESSO.Value)+'-NFSe.xml';
        NFSe.ConsultarNFSePorChave(Trim(DM.TBNfseNFS_CHAVEACESSO.Value));

        {$REGION 'ChecarResposta(tmConsultarNFSePorChave)'}
        Log.Add('');
        Log.Add(Separador);
        Log.Add('Método Executado...: '+MetodoToStr(NFSe.WebService.ConsultaNFSe.Metodo));
        Log.Add(Separador);
        Log.Add('--- Parâmetros de Envio ---');
        Log.Add('Chave da NFSe......: '+NFSe.WebService.ConsultaNFSe.InfConsultaNFSe.ChaveNFSe);
        Log.Add('--- Parâmetros de Retorno ---');
        Log.Add('Sucesso............: '+BoolToStr(NFSe.WebService.ConsultaNFSe.Sucesso,True));
        ListarEventos(Log,'Erro(s):',NFSe.WebService.ConsultaNFSe.Erros);
        ListarEventos(Log,'Alerta(s):',NFSe.WebService.ConsultaNFSe.Alertas);
        {$ENDREGION}

        if Trim(NFSe.WebService.ConsultaNFSe.XmlRetorno)<>'' then
        begin
          if Trim(NFSe.WebService.ConsultaNFSe.XmlRetorno).StartsWith('<') then
          SalvarTexto(Pasta+Arquivo,NFSe.WebService.ConsultaNFSe.XmlRetorno) else
          ExtrairXmlDoBase64Zipado(NFSe.WebService.ConsultaNFSe.XmlRetorno,Pasta+Arquivo);
          Log.Add('Arquivo gravado....: '+Arquivo);
        end;
      end;

      AbrirNfse(DM,NFS_CODIGO);
      Result:=RetornoComLog(DM,Log,[]);
    except on ex:Exception do
      begin
        if DM.TBNfse.State in [dsEdit,dsInsert] then DM.TBNfse.Cancel;
        FormMain.Logar(PrefixLog+'(consultar) exception: '+ex.Message);
        if Log.Count>1 then
        Result:=RetornoErro(ex.Message+#13#10#13#10+Log.Text) else
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    NFSe.Free;
    Log.Free;
  end;
end;

//###### CANCELAMENTO #######

function Cancelar(DM: TDMFirenet; Req: THorseRequest; const Empresa: String): TJSONObject;
//op cancelar (CancelarNota1Click + FormNfseCancelar): NFS_CODIGO, JUSTIFICATIVA (15 a 50 caracteres) e CODIGO (codigo de cancelamento:
//1 erro de emissao, 2 servico nao concluido, 3 RPS cancelado na emissao; padrao 1). Evento de cancelamento na prefeitura; com sucesso,
//grava os dados do cancelamento e faz o estorno (EstornarNfse: contas a receber em aberto canceladas e status C).
//Se a nota ja tem o cancelamento gravado (o estorno falhou antes), so refaz o estorno. Devolve {LOG, NFSE}.
var
  NFSe: TACBrNFSeX;
  InfEvento: TInfEvento;
  Log: TStringList;
  NFS_CODIGO: Integer;
  Justificativa, Codigo, Apelido, Pasta: String;
begin
  NFSe:=nil;
  Log:=TStringList.Create;
  try
    try
      NFS_CODIGO:=SoNumeros(Req.ContentFields.Field('NFS_CODIGO').AsString);
      Justificativa:=Trim(StringReplace(StringReplace(Req.ContentFields.Field('JUSTIFICATIVA').AsString,#13,' ',[rfReplaceAll]),#10,' ',[rfReplaceAll]));
      Codigo:=Trim(Req.ContentFields.Field('CODIGO').AsString);
      if Codigo='' then Codigo:='1';
      Apelido:=ApelidoUsuario(Req);
      FormMain.Logar(PrefixLog+'(cancelar) '+NFS_CODIGO.ToString+' por '+Apelido);

      AbrirNfse(DM,NFS_CODIGO);
      if DM.TBNfseNFS_STATUS.Value='C' then raise Exception.Create('NFS-e já cancelada.');
      if DM.TBNfseNFS_STATUS.Value='I' then raise Exception.Create('NFS-e já inutilizada.');
      if DM.TBNfseNFS_STATUS.Value='A' then raise Exception.Create('NFS-e ainda não finalizada.');

      if DM.TBNfseNFS_CANCELAMENTODATA.IsNull then
      begin
        if (Length(Justificativa)<15) or (Length(Justificativa)>50) then
        raise Exception.Create('Justificativa Inválida!'+#13#10+'Deve ter entre 15 e 50 caracteres.');
        if StrToIntDef(Codigo,0)<=0 then
        raise Exception.Create('Código de cancelamento inválido.');

        Pasta:=PastaNfse(DM,Empresa);
        Log.Add('Cancelamento de NFS-e...');
        NFSe:=TACBrNFSeX.Create(nil);
        ConfigurarNFSe(DM,NFSe,Pasta);

        InfEvento:=TInfEvento.Create;
        try
          InfEvento.pedRegEvento.tpAmb:=NFSe.Configuracoes.WebServices.AmbienteCodigo;
          InfEvento.pedRegEvento.verAplic:='Runtime';
          InfEvento.pedRegEvento.dhEvento:=Now;
          InfEvento.pedRegEvento.chNFSe:=Trim(DM.TBNfseNFS_CHAVEACESSO.Value);
          InfEvento.pedRegEvento.nPedRegEvento:=1;
          InfEvento.pedRegEvento.tpEvento:=ACBrNFSeXConversao.teCancelamento;
          InfEvento.pedRegEvento.cMotivo:=StrToIntDef(Codigo,1);
          InfEvento.pedRegEvento.xMotivo:=Justificativa;
          NFSe.EnviarEvento(InfEvento);
        finally
          InfEvento.Free;
        end;

        {$REGION 'ChecarResposta(tmEnviarEvento)'}
        CabecalhoLog(NFSe,Log);
        Log.Add(Separador);
        Log.Add('Método Executado...: '+MetodoToStr(tmEnviarEvento));
        Log.Add(Separador);
        Log.Add('--- Parâmetros de Envio');
        Log.Add('Chave NFSe.........: '+NFSe.WebService.EnviarEvento.InfEvento.pedRegEvento.chNFSe);
        Log.Add('Evento.............: '+tpEventoToDesc(NFSe.WebService.EnviarEvento.InfEvento.pedRegEvento.tpEvento));
        Log.Add('--- Parâmetros de Retorno');
        Log.Add('Chave NFSe.........: '+NFSe.WebService.EnviarEvento.idNota);
        Log.Add('Data...............: '+FormatDateTime('dd"/"mm"/"yyyy',NFSe.WebService.EnviarEvento.Data));
        Log.Add('Tipo Evento........: '+tpEventoToDesc(NFSe.WebService.EnviarEvento.tpEvento));
        Log.Add('Num. Seq. Evento...: '+IntToStr(NFSe.WebService.EnviarEvento.nSeqEvento));
        Log.Add('ID do Evento.......: '+NFSe.WebService.EnviarEvento.idEvento);
        Log.Add('Sucesso............: '+BoolToStr(NFSe.WebService.EnviarEvento.Sucesso,True));
        ListarEventos(Log,'Erro(s):',NFSe.WebService.EnviarEvento.Erros);
        ListarEventos(Log,'Alerta(s):',NFSe.WebService.EnviarEvento.Alertas);
        {$ENDREGION}

        if not NFSe.WebService.EnviarEvento.Sucesso then
        raise Exception.Create('A prefeitura não cancelou a NFS-e.');

        //grava o cancelamento logo depois do retorno (fora da transacao do estorno).
        AbrirNfse(DM,NFS_CODIGO);
        DM.TBNfse.Edit;
        DM.TBNfseNFS_CANCELAMENTOCODIGO.Value:=Copy(Codigo,1,DM.TBNfseNFS_CANCELAMENTOCODIGO.Size);
        DM.TBNfseNFS_CANCELAMENTODATA.Value:=Date;
        DM.TBNfseNFS_CANCELAMENTOHORA.Value:=Time;
        DM.TBNfseNFS_CANCELAMENTOMOTIVO.Value:=Copy(Justificativa,1,DM.TBNfseNFS_CANCELAMENTOMOTIVO.Size);
        DM.TBNfseNFS_USUARIO.Value:=Copy(Apelido,1,DM.TBNfseNFS_USUARIO.Size);
        DM.TBNfseNFS_DTATUALIZACAO.Value:=Date;
        DM.TBNfseNFS_HRATUALIZACAO.Value:=Time;
        DM.TBNfse.Post;
        Log.Add('');
      end else
      Log.Add('A NFS-e já foi cancelada na prefeitura em '+FormatDateTime('dd"/"mm"/"yyyy',DM.TBNfseNFS_CANCELAMENTODATA.Value)+
              ': refazendo só o estorno.');

      EstornarNfse(DM,Apelido,Log);
      FormMain.Logar(PrefixLog+'(cancelar) '+NFS_CODIGO.ToString+' cancelada.');
      Result:=RetornoComLog(DM,Log,[]);
    except on ex:Exception do
      begin
        if DM.TBNfse.State in [dsEdit,dsInsert] then DM.TBNfse.Cancel;
        FormMain.Logar(PrefixLog+'(cancelar) exception: '+ex.Message);
        if Log.Count>1 then
        Result:=RetornoErro(ex.Message+#13#10#13#10+Log.Text) else
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    NFSe.Free;
    Log.Free;
  end;
end;

end.
