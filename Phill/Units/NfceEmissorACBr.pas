//Atualizacoes:
//2026.12.11 - Criada: emissor da NFC-e pelo ACBr (TACBrNFe criado por requisicao). Alimentar = AlimentarNFCeRTC do FormNfcePagamento
//             do Firenet (copiado por script; so o leiaute da reforma tributaria), Configurar = ConfigurarACBrNFe do DataMod com o
//             certificado da base (CarregarCertificadoEmpresa). Envio sincrono, emissao off-line, transmissao da off-line, consulta,
//             cancelamento, inutilizacao e status do servico.
unit NfceEmissorACBr;

//##############################################################################
// Trocas em relacao ao Firenet:                                              //
// - certificado: o A1 guardado na base (CERTIFICADOS), sem os PAR_LIB*;      //
// - schemas: <pasta do Phill.exe>\Schemas\NFe (os do ACBr servem a NFC-e);   //
// - tpEmis pelo NFC_TIPOEMISSAO da nota (o mesmo da chave de acesso), e nao  //
//   pelo PAR_NFCETIPOEMISSAO de agora;                                       //
// - responsavel tecnico pelas constantes do NfceEmissor (a TBEmpresa do      //
//   Phill nao tem os EMP_NOSSO*);                                            //
// - verProc = VersaoProcesso;                                                //
// - o XML assinado e gravado antes do envio (no Firenet saia sem assinatura  //
//   por causa do GerarNFe depois do Assinar).                                //
//##############################################################################

interface

uses System.SysUtils, System.Classes, DataModFirenet, NfceEmissor, ACBrNFe;

type
  TNfceEmissorACBr = class(TNfceEmissor)
  private
    ACBr: TACBrNFe;
    FErroInterno: Integer;
    FErroURL: String;
    procedure Configurar(const TipoEmissao: String);
    procedure Alimentar;
    procedure TransmitError(const HttpError, InternalError: Integer; const URL, DadosEnviados, SoapAction: String;
      var Retentar, Tratado: Boolean);
    function Pasta(Emissao: TDate): String;
    procedure RetornoEnvio(var R: TNfceRetorno; const Erro, Arquivo: String);
  public
    constructor Create(ADM: TDMFirenet; const AEmpresa: String); override;
    destructor Destroy; override;
    function Enviar: TNfceRetorno; override;
    function GerarOffline(const Justificativa: String; Entrada: TDateTime): TNfceRetorno; override;
    function TransmitirOffline(Emissao: TDate; const Chave: String): TNfceRetorno; override;
    function Consultar(Emissao: TDate; const Chave: String): TNfceRetorno; override;
    function Cancelar(Emissao: TDate; const Chave, Protocolo, Justificativa: String): TNfceRetorno; override;
    function Inutilizar(Emissao: TDate; const ArquivoBase: String; Modelo, Serie, NumeroInicial, NumeroFinal: Integer;
      const Justificativa: String): TNfceRetorno; override;
    function StatusServico: TNfceRetorno; override;
  end;

implementation
uses System.StrUtils, System.IOUtils, ACBrDFe, ACBrDFeSSL, ACBrDFe.Conversao, pcnConversao, pcnConversaoNFe,
     Funcoes, NfceComum, Certificados;

constructor TNfceEmissorACBr.Create(ADM: TDMFirenet; const AEmpresa: String);
begin
  inherited Create(ADM,AEmpresa);
  ACBr:=TACBrNFe.Create(nil);
  ACBr.OnTransmitError:=TransmitError;
end;

destructor TNfceEmissorACBr.Destroy;
begin
  ACBr.Free;
  inherited;
end;

function TNfceEmissorACBr.Pasta(Emissao: TDate): String;
begin
  Result:=PastaNfce(FEmpresa,Emissao);
  if not ForceDirectories(Result) then
  raise Exception.Create('Não foi possível criar a pasta dos XMLs da NFC-e.');
end;

procedure TNfceEmissorACBr.TransmitError(const HttpError, InternalError: Integer; const URL, DadosEnviados, SoapAction: String;
  var Retentar, Tratado: Boolean);
//EventNFeTransmitError do FormNfceCaixa do Firenet: InternalError<>0 = falha de comunicacao (vira contingencia).
begin
  FErroInterno:=InternalError;
  if FErroInterno=0 then FErroInterno:=HttpError;
  FErroURL:=URL;
  Retentar:=False;
end;

procedure TNfceEmissorACBr.Configurar(const TipoEmissao: String);
//ConfigurarACBrNFe do DataMod do Firenet.
var OK: Boolean;
begin
  FDM.AbrirEmpresaParametros;
  FErroInterno:=0;
  FErroURL:='';
  ACBr.NotasFiscais.Clear;

  ACBr.Configuracoes.Arquivos.AdicionarLiteral:=False;
  ACBr.Configuracoes.Arquivos.EmissaoPathNFe  :=True;
  ACBr.Configuracoes.Arquivos.SepararPorCNPJ  :=False;
  ACBr.Configuracoes.Arquivos.SepararPorModelo:=False;
  ACBr.Configuracoes.Arquivos.Salvar          :=False;
  ACBr.Configuracoes.Arquivos.SalvarApenasNFeProcessadas:=False;
  ACBr.Configuracoes.Arquivos.PathSchemas     :=ExtractFilePath(ParamStr(0))+'Schemas\NFe';

  ACBr.Configuracoes.Geral.Salvar             :=False;
  if Copy(TipoEmissao,1,1)='9' then
  ACBr.Configuracoes.Geral.FormaEmissao       :=teOffLine else
  ACBr.Configuracoes.Geral.FormaEmissao       :=teNormal;
  if Trim(FDM.TBParametrosPAR_TIPOAMBIENTENFCE.Value)='1' then //producao
  begin
    ACBr.Configuracoes.Geral.CSC              :=FDM.TBParametrosPAR_NFCECSC.Value;
    ACBr.Configuracoes.Geral.IdCSC            :=FDM.TBParametrosPAR_NFCECSCID.Value;
  end else
  begin //homologacao.
    ACBr.Configuracoes.Geral.CSC              :=FDM.TBParametrosPAR_NFCECSCHOMOLOGACAO.Value;
    ACBr.Configuracoes.Geral.IdCSC            :=FDM.TBParametrosPAR_NFCECSCIDHOMOLOGACAO.Value;
  end;
  ACBr.Configuracoes.Geral.ExibirErroSchema   :=True;
  ACBr.Configuracoes.Geral.RetirarAcentos     :=True;
  ACBr.Configuracoes.Geral.ModeloDF           :=moNFCe;
  ACBr.Configuracoes.Geral.VersaoDF           :=ve400;
  ACBr.Configuracoes.Geral.VersaoQRCode       :=veqr200;

  CarregarCertificadoEmpresa(FDM,ACBr); //SSL (OpenSSL + libxml2) e o A1 da base.

  ACBr.Configuracoes.WebServices.Salvar    :=False;
  ACBr.Configuracoes.WebServices.Ambiente  :=StrToTpAmb(OK,Trim(FDM.TBParametrosPAR_TIPOAMBIENTENFCE.Value));
  ACBr.Configuracoes.WebServices.Visualizar:=False;
  ACBr.Configuracoes.WebServices.UF        :=FDM.TBEmpresaEMP_ESTADO.Value;
  if FDM.TBParametrosPAR_NFCETIMEOUT.Value>0 then
  ACBr.Configuracoes.WebServices.TimeOut   :=FDM.TBParametrosPAR_NFCETIMEOUT.Value else
  ACBr.Configuracoes.WebServices.TimeOut   :=15000;
  if FDM.TBParametrosPAR_PROXY.Value='S' then
  begin
    ACBr.Configuracoes.WebServices.ProxyHost:=FDM.TBParametrosPAR_PROXYENDERECO.Value;
    ACBr.Configuracoes.WebServices.ProxyPort:=IntToStr(FDM.TBParametrosPAR_PROXYPORTA.Value);
    ACBr.Configuracoes.WebServices.ProxyUser:=FDM.TBParametrosPAR_PROXYUSER.Value;
    ACBr.Configuracoes.WebServices.ProxyPass:=FDM.TBParametrosPAR_PROXYPASSWORD.Value;
  end;
end;

procedure TNfceEmissorACBr.Alimentar;
//AlimentarNFCeRTC do FormNfcePagamento do Firenet (copiado por script).
var OK: Boolean;
begin
  ACBr.Tag:=0;
  ACBr.NotasFiscais.Clear;

  with ACBr.NotasFiscais.Add do //objeto NFe
  begin
    //NFe.infNFe

    {$REGION 'Ide - Dados da NFCe'}
    NFe.Ide.cUF                 :=FDM.TBEmpresaEMP_ESTADOCODIGO.Value;  // SC -> Código da UF
    NFe.Ide.cNF                 :=StrToInt(FDM.TBNfceNFC_CODIGONUMERICO.Value);
    NFe.Ide.cMunFG              :=FDM.TBEmpresaEMP_CIDADECODIGO.Value;
    NFe.Ide.cMunFGIBS           :=FDM.TBEmpresaEMP_CIDADECODIGO.Value;
    NFe.Ide.cDV                 :=StrToInt(Copy(FDM.TBNfceNFC_CHAVEACESSO.Value,44,1));
    NFe.Ide.dEmi                :=now;
    //NFe.Ide.dSaiEnt:=
    if FDM.TBNfceNFC_TIPOEMISSAO.Value<>'1 - NORMAL' then
    begin
      NFe.Ide.dhCont:=Now;
      NFe.Ide.xJust:=FDM.TBParametrosPAR_NFCECONTINGENCIAJUST.Value;
    end;
    NFe.Ide.finNFe              :=fnNormal;
    NFe.Ide.gCompraGov.tpEnteGov:=tcgNenhum; //tcgNenhum, tcgUniao, tcgEstados, tcgDistritoFederal, tcgMunicipios.
    NFe.Ide.gCompraGov.pRedutor :=0;
    NFe.Ide.gCompraGov.tpOperGov:=togNenhum; //togNenhum, togFornecimento, togRecebimentoPag
    NFe.Ide.indFinal            :=cfConsumidorFinal;
    NFe.Ide.indPres             :=pcPresencial;
    NFe.Ide.modelo              :=65; // NFC-e
    NFe.Ide.natOp               :=FDM.TBNfceNFC_CFOP.Value.ToString;
    NFe.Ide.nNF                 :=FDM.TBNfceNFC_CODIGO.Value;
    NFe.Ide.serie               :=FDM.TBNfceNFC_SERIE.Value;
    NFe.Ide.tpNF                :=tnSaida;
    NFe.Ide.tpNFDebito          :=TtpNFDebito.tdNenhum; //tdNenhum, tdTransferenciaCreditoCooperativa, tdAnulacao, tdDebitosNaoProcessadas, tdMultaJuros, tdTransferenciaCreditoSucessao, tdPagamentoAntecipado, tdPerdaEmEstoque
    NFe.Ide.tpImp               :=tiNFCe;
    NFe.Ide.tpEmis              :=StrToTpEmis(OK,Copy(FDM.TBNfceNFC_TIPOEMISSAO.Value,1,1));
    NFe.Ide.tpAmb               :=StrToTpAmb(OK,FDM.TBParametrosPAR_TIPOAMBIENTENFCE.Value); //taHomologacao; //taProducao;  // Altere para taHomologacao se for testes
    NFe.Ide.procEmi             :=peAplicativoContribuinte;
    NFe.Ide.verProc             :=VersaoProcesso;
    {$ENDREGION}

    {$REGION 'Emit - Dados do emitente'}
    NFe.Emit.CNPJCPF          :=SoDigitos(FDM.TBEmpresaEMP_CNPJ.Value);
    NFe.Emit.xNome            :=FDM.TBEmpresaEMP_NOME.Value;
    NFe.Emit.xFant            :=FDM.TBEmpresaEMP_NOMEFANTASIA.Value;
    NFe.Emit.EnderEmit.xLgr   :=FDM.TBEmpresaEMP_ENDERECO.Value;
    NFe.Emit.EnderEmit.nro    :=FDM.TBEmpresaEMP_NUMERO.Value;
    NFe.Emit.EnderEmit.xCpl   :='';
    NFe.Emit.EnderEmit.xBairro:=FDM.TBEmpresaEMP_BAIRRO.Value;
    NFe.Emit.EnderEmit.cMun   :=FDM.TBEmpresaEMP_CIDADECODIGO.Value;
    NFe.Emit.EnderEmit.xMun   :=FDM.TBEmpresaEMP_CIDADE.Value;
    NFe.Emit.EnderEmit.UF     :=FDM.TBEmpresaEMP_ESTADO.Value;
    NFe.Emit.EnderEmit.CEP    :=StrToIntDef(SoDigitos(FDM.TBEmpresaEMP_CEP.Value),0);
    NFe.Emit.EnderEmit.cPais  :=FDM.TBEmpresaEMP_PAISCODIGO.Value;
    NFe.Emit.EnderEmit.xPais  :=FDM.TBEmpresaEMP_PAIS.Value;
    NFe.Emit.EnderEmit.fone   :=SoDigitos(FDM.TBEmpresaEMP_FONE1.Value);
    NFe.Emit.IE               :=SoDigitos(FDM.TBEmpresaEMP_IE.Value);
    NFe.Emit.IEST             :=''; //preencher conforme o estado do cliente. SoDigitos(FDM.TBEmpresaEMP_IE.Value);
    NFe.Emit.IM               :=SoDigitos(FDM.TBEmpresaEMP_IM.Value);
    NFe.Emit.CNAE             :=SoDigitos(FDM.TBEmpresaEMP_CNAE.Value);
    if FDM.TBEmpresaEMP_ENQUADRAMENTO.Value='1 - SIMPLES NACIONAL' then //1 - SIMPLES NACIONAL, 2 - LUCRO PRESUMIDO, 3 - LUCRO REAL
    NFe.Emit.CRT              :=pcnConversaoNFe.TpcnCRT.crtSimplesNacional else
    NFe.Emit.CRT              :=pcnConversaoNFe.TpcnCRT.crtRegimeNormal;
    {$ENDREGION}

    //nfe.Avulsa

    {$REGION 'Dest - Dados do cliente'}
    NFe.Dest.xNome:='CONSUMIDOR FINAL';
    NFe.Dest.indIEDest:=inNaoContribuinte;
    if FDM.TBNfceNFC_CLIENTE.Value<>1 then
    begin
      if SoDigitos(FDM.TBNfceNFC_CNPJ.Value)<>'' then
      NFe.Dest.CNPJCPF          :=SoDigitos(FDM.TBNfceNFC_CNPJ.Value) else
      NFe.Dest.CNPJCPF          :=SoDigitos(FDM.TBNfceNFC_CPF.Value);
      NFe.Dest.idEstrangeiro    :='';
      NFe.Dest.xNome            :=FDM.TBNfceNFC_NOME.Value;
      NFe.Dest.EnderDest.xLgr   :=FDM.TBNfceNFC_ENDERECO.Value;
      NFe.Dest.EnderDest.nro    :=IfThen(FDM.TBNfceNFC_NUMERO.Value='','0',FDM.TBNfceNFC_NUMERO.Value);
      NFe.Dest.EnderDest.xCpl   :=FDM.TBNfceNFC_COMPLEMENTO.Value;
      NFe.Dest.EnderDest.xBairro:=FDM.TBNfceNFC_BAIRRO.Value;
      NFe.Dest.EnderDest.cMun   :=FDM.TBNfceNFC_CIDADECODIGO.Value;
      NFe.Dest.EnderDest.xMun   :=FDM.TBNfceNFC_CIDADE.Value;
      NFe.Dest.EnderDest.UF     :=FDM.TBNfceNFC_ESTADO.Value;
      NFe.Dest.EnderDest.CEP    :=StrToIntDef(SoDigitos(FDM.TBNfceNFC_CEP.Value),0);
      NFe.Dest.EnderDest.cPais  :=1058;
      NFe.Dest.EnderDest.xPais  :='BRASIL';
      NFe.Dest.EnderDest.fone   :=SoDigitos(FDM.TBNfceNFC_FONE1.Value);
      NFe.Dest.indIEDest        :=inNaoContribuinte;
      NFe.Dest.IE               :=FDM.TBNfceNFC_IE.Value
      //NFe.Dest.ISUF
      //NFe.Dest.IM
      //NFe.Dest.Email:=
    end;
    {$ENDREGION}

    //NFe.Retirada
    //NFe.Entrega

    {$REGION 'autXML - CNPJs autorizados a baixar o XML.'}
    if not FDM.TBEmpresaFOR_CNPJ.IsNull then
    begin
      with NFe.autXML.New do
      begin
        CNPJCPF:=SoDigitos(FDM.TBEmpresaFOR_CNPJ.Value);
      end;
    end;
    {$ENDREGION}

    {$REGION 'Det - Adição dos itens da NFCe'}
    //fecha e abre a tabela de itens para ordenar pela sequencia correta.
    AbrirItensNfce(FDM);
    FDM.TBNfceItens.DisableControls;
    FDM.TBNfceItens.First;
    while not FDM.TBNfceItens.eof do
    begin
      with NFe.Det.New do
      begin
        FDM.TBClassTrib.Close;
        FDM.TBClassTrib.ParamByName('codigo').AsString:=FDM.TBNfceItensNCI_CLASSTRIBIBSCBS.Value;
        FDM.TBClassTrib.Open;

        {$REGION 'Dados do produto'}
        Prod.cProd      :=FDM.TBNfceItensNCI_PRODUTO.Value.ToString;
        Prod.nItem      :=FDM.TBNfceItensNCI_SEQUENCIA.Value;
        Prod.cEAN       :=FDM.TBNfceItensNCI_CODIGOBARRAS.Value;
        Prod.cBarra     :=FDM.TBNfceItensNCI_CODIGOBARRAS.Value;
        Prod.xProd      :=FDM.TBNfceItensNCI_DESCRICAO.Value;
        Prod.NCM        :=FDM.TBNfceItensNCI_CLASSFISCAL.Value;
        //Prod.NVE.
        Prod.EXTIPI     :=FDM.TBNfceItensNCI_EXCECAO.Value.ToString;
        if FDM.TBNfceItensNCI_EXCECAO.Value=0 then
        Prod.EXTIPI     :='';

        Prod.CFOP       :=FDM.TBNfceItensNCI_CFOP.Value.ToString;
        Prod.uCom       :=FDM.TBNfceItensNCI_UNIDADE.Value;
        Prod.qCom       :=FDM.TBNfceItensNCI_QUANTIDADE.AsExtended;
        Prod.vUnCom     :=FDM.TBNfceItensNCI_VALORUNIT.AsExtended;
        Prod.vProd      :=FDM.TBNfceItensNCI_VALORTOTAL.AsExtended;
        Prod.cEANTrib   :=FDM.TBNfceItensNCI_CODIGOBARRAS.Value;
        Prod.cBarraTrib :=FDM.TBNfceItensNCI_CODIGOBARRAS.Value;
        Prod.uTrib      :=FDM.TBNfceItensNCI_UNIDADE.Value;
        Prod.qTrib      :=FDM.TBNfceItensNCI_QUANTIDADE.AsExtended;
        Prod.vUnTrib    :=FDM.TBNfceItensNCI_VALORUNIT.AsExtended;
        Prod.vFrete     :=FDM.TBNfceItensNCI_VALORFRETE.AsExtended;
        //Prod.vSeg
        Prod.vDesc      :=Decimais(FDM.TBNfceItensNCI_DESCVALOR.AsExtended,2);
        Prod.vOutro     :=FDM.TBNfceItensNCI_VALORACESSORIAS.AsExtended;
        Prod.IndTot     :=itSomaTotalNFe;
        //Prod.DI
        //Prod.xPed
        //Prod.nItemPed
        //Prod.detExport
        //Prod.rastro
        //Prod.veicProd
        //Prod.med
        //Prod.arma
        //Prod.comb
        //Prod.nRECOPI
        //Prod.nFCI
        Prod.CEST       :=FDM.TBNfceItensNCI_CEST.Value;
        //Prod.indEscala
        //Prod.CNPJFab
        Prod.cBenef     :=FDM.TBNfceItensNCI_BENEFICIO.Value;
        //Prod.CredPresumido
        //Prod.indBemMovelUsado:=tieSim, tieNao;
        Prod.tpCredPresIBSZFM:=tcpNenhum;
        {$ENDREGION}

        {$REGION 'ICMS do produto'}
        case StrToInt(Copy(FDM.TBNfceItensNCI_ORIGEM.Value,0,1)) of
          0: Imposto.ICMS.orig:=oeNacional;
          1: Imposto.ICMS.orig:=oeEstrangeiraImportacaoDireta;
          2: Imposto.ICMS.orig:=oeEstrangeiraAdquiridaBrasil;
          3: Imposto.ICMS.orig:=oeNacionalConteudoImportacaoSuperior40;
          4: Imposto.ICMS.orig:=oeNacionalProcessosBasicos;
          5: Imposto.ICMS.orig:=oeNacionalConteudoImportacaoInferiorIgual40;
          6: Imposto.ICMS.orig:=oeEstrangeiraImportacaoDiretaSemSimilar;
          7: Imposto.ICMS.orig:=oeEstrangeiraAdquiridaBrasilSemSimilar;
          8: Imposto.ICMS.orig:=oeNacionalConteudoImportacaoSuperior70;
        end;
        case FDM.TBNfceItensNCI_CSTICMS.Value of
          {$REGION 'cst icms'}
          00: Imposto.ICMS.CST:=TpcnCSTIcms.cst00;
          01: Imposto.ICMS.CST:=TpcnCSTIcms.cst01;
          02: Imposto.ICMS.CST:=TpcnCSTIcms.cst02;
          10: Imposto.ICMS.CST:=TpcnCSTIcms.cst10;
          12: Imposto.ICMS.CST:=TpcnCSTIcms.cst12;
          13: Imposto.ICMS.CST:=TpcnCSTIcms.cst13;
          14: Imposto.ICMS.CST:=TpcnCSTIcms.cst14;
          15: Imposto.ICMS.CST:=TpcnCSTIcms.cst15;
          20: Imposto.ICMS.CST:=TpcnCSTIcms.cst20;
          21: Imposto.ICMS.CST:=TpcnCSTIcms.cst21;
          30: Imposto.ICMS.CST:=TpcnCSTIcms.cst30;
          40: Imposto.ICMS.CST:=TpcnCSTIcms.cst40;
          41: Imposto.ICMS.CST:=TpcnCSTIcms.cst41;
          45: Imposto.ICMS.CST:=TpcnCSTIcms.cst45;
          50: Imposto.ICMS.CST:=TpcnCSTIcms.cst50;
          51: Imposto.ICMS.CST:=TpcnCSTIcms.cst51;
          53: Imposto.ICMS.CST:=TpcnCSTIcms.cst53;
          60: Imposto.ICMS.CST:=TpcnCSTIcms.cst60;
          61: Imposto.ICMS.CST:=TpcnCSTIcms.cst61;
          70: Imposto.ICMS.CST:=TpcnCSTIcms.cst70;
          72: Imposto.ICMS.CST:=TpcnCSTIcms.cst72;
          73: Imposto.ICMS.CST:=TpcnCSTIcms.cst73;
          74: Imposto.ICMS.CST:=TpcnCSTIcms.cst74;
          80: Imposto.ICMS.CST:=TpcnCSTIcms.cst80; //apenas para cte.
          81: Imposto.ICMS.CST:=TpcnCSTIcms.cst81; //apenas para cte.
          90: Imposto.ICMS.CST:=TpcnCSTIcms.cst90;
          101: Imposto.ICMS.CSOSN:=TpcnCSOSNIcms.csosn101;
          102: Imposto.ICMS.CSOSN:=TpcnCSOSNIcms.csosn102;
          104: Imposto.ICMS.CSOSN:=TpcnCSOSNIcms.csosn103;
          201: Imposto.ICMS.CSOSN:=TpcnCSOSNIcms.csosn201;
          202: Imposto.ICMS.CSOSN:=TpcnCSOSNIcms.csosn202;
          203: Imposto.ICMS.CSOSN:=TpcnCSOSNIcms.csosn203;
          300: Imposto.ICMS.CSOSN:=TpcnCSOSNIcms.csosn300;
          400: Imposto.ICMS.CSOSN:=TpcnCSOSNIcms.csosn400;
          500: Imposto.ICMS.CSOSN:=TpcnCSOSNIcms.csosn500;
          900: Imposto.ICMS.CSOSN:=TpcnCSOSNIcms.csosn900;
          {$ENDREGION}
        end;
        Imposto.ICMS.ModBC    :=dbiValorOperacao;
        Imposto.ICMS.pRedBC   :=FDM.TBNfceItensNCI_ALIQICMSRED.AsExtended;
        Imposto.ICMS.vBC      :=FDM.TBNfceItensNCI_BASEICMS.AsExtended;
        Imposto.ICMS.pICMS    :=FDM.TBNfceItensNCI_ALIQICMS.AsExtended;
        Imposto.ICMS.vICMS    :=FDM.TBNfceItensNCI_VALORICMS.AsExtended;
        Imposto.ICMS.modBCST  :=dbisValordaOperacao;
        Imposto.ICMS.pMVAST   :=FDM.TBNfceItensNCI_ALIQICMSADICST.AsExtended;
        Imposto.ICMS.pRedBCST :=FDM.TBNfceItensNCI_ALIQICMSRED.AsExtended; //usar o mesmo?
        Imposto.ICMS.vBCST    :=FDM.TBNfceItensNCI_BASEICMSST.AsExtended;
        Imposto.ICMS.pICMSST  :=FDM.TBNfceItensNCI_ALIQICMSST.AsExtended;
        Imposto.ICMS.vICMSST  :=FDM.TBNfceItensNCI_VALORICMSST.AsExtended;
        Imposto.ICMS.UFST     :=''; //??
        //Imposto.ICMS.pBCOp
        //Imposto.ICMS.vBCSTRet :=//criar campo?
        //Imposto.ICMS.vICMSSTRet
        //Imposto.ICMS.motDesICMS
        //Imposto.ICMS.pCredSN
        //Imposto.ICMS.vCredICMSSN
        //Imposto.ICMS.vBCSTDest
        //Imposto.ICMS.vICMSSTDest
        //Imposto.ICMS.vICMSDeson
        //Imposto.ICMS.vICMSOp
        //Imposto.ICMS.pDif
        //Imposto.ICMS.vICMSDif
        //Imposto.ICMS.vBCFCP
        //Imposto.ICMS.pFCP
        //Imposto.ICMS.vFCP
        //Imposto.ICMS.vBCFCPST
        //Imposto.ICMS.pFCPST
        //Imposto.ICMS.vFCPST
        //Imposto.ICMS.vBCFCPSTRet
        //Imposto.ICMS.pFCPSTRet
        //Imposto.ICMS.vFCPSTRet
        //Imposto.ICMS.pST
        //Imposto.ICMS.pRedBCEfet
        //Imposto.ICMS.vBCEfet
        //Imposto.ICMS.adRemICMS
        //Imposto.ICMS.vICMSMono
        //Imposto.ICMS.qBCMono
        //Imposto.ICMS.adRemICMSReten
        //Imposto.ICMS.vICMSMonoReten
        //Imposto.ICMS.qBCMonoReten
        //Imposto.ICMS.pRedAdRem
        //Imposto.ICMS.motRedAdRem
        //Imposto.ICMS.vICMSMonoOp
        //Imposto.ICMS.vICMSMonoDif
        //Imposto.ICMS.adRemICMSRet
        //Imposto.ICMS.vICMSMonoRet
        //Imposto.ICMS.qBCMonoRet
        //Imposto.ICMS.indDeduzDeson
        Imposto.ICMS.cBenefRBC:=FDM.TBNfceItensNCI_BENEFICIO.Value;
        {$ENDREGION}

        {$REGION 'IPI - Ipi do produto - nfce nao tem IPI'}
        {Imposto.IPI.clEnq   :='999';
        //Imposto.IPI.CNPJProd:=
        //Imposto.IPI.cSelo   :=
        //Imposto.IPI.qSelo   :=
        Imposto.IPI.cEnq    :='999';
        case FDM.TBNfceItensNCI_CSTIPI.Value of
          00: Imposto.IPI.CST:=ipi00;
          01: Imposto.IPI.CST:=ipi01;
          02: Imposto.IPI.CST:=ipi02;
          03: Imposto.IPI.CST:=ipi03;
          04: Imposto.IPI.CST:=ipi04;
          05: Imposto.IPI.CST:=ipi05;
          49: Imposto.IPI.CST:=ipi49;
          50: Imposto.IPI.CST:=ipi50;
          51: Imposto.IPI.CST:=ipi51;
          52: Imposto.IPI.CST:=ipi52;
          53: Imposto.IPI.CST:=ipi53;
          54: Imposto.IPI.CST:=ipi54;
          55: Imposto.IPI.CST:=ipi55;
          99: Imposto.IPI.CST:=ipi99;
        end;
        Imposto.IPI.vBC     :=FDM.TBNfceItensNCI_BASEIPI.AsExtended;
        //Imposto.IPI.qUnid   :=
        //Imposto.IPI.vUnid   :=
        Imposto.IPI.pIPI    :=FDM.TBNfceItensNCI_ALIQIPI.AsExtended;
        Imposto.IPI.vIPI    :=FDM.TBNfceItensNCI_VALORIPI.AsExtended;}
        {$ENDREGION}

        {$REGION 'PIS - Pis do produto'}
        case FDM.TBNfceItensNCI_CSTPIS.Value of
          {$REGION 'CST PIS'}
          01: Imposto.PIS.CST:=pis01;
          02: Imposto.PIS.CST:=pis02;
          03: Imposto.PIS.CST:=pis03;
          04: Imposto.PIS.CST:=pis04;
          05: Imposto.PIS.CST:=pis05;
          06: Imposto.PIS.CST:=pis06;
          07: Imposto.PIS.CST:=pis07;
          08: Imposto.PIS.CST:=pis08;
          09: Imposto.PIS.CST:=pis09;
          49: Imposto.PIS.CST:=pis49;
          50: Imposto.PIS.CST:=pis50;
          51: Imposto.PIS.CST:=pis51;
          52: Imposto.PIS.CST:=pis52;
          53: Imposto.PIS.CST:=pis53;
          54: Imposto.PIS.CST:=pis54;
          55: Imposto.PIS.CST:=pis55;
          56: Imposto.PIS.CST:=pis56;
          60: Imposto.PIS.CST:=pis60;
          61: Imposto.PIS.CST:=pis61;
          62: Imposto.PIS.CST:=pis62;
          63: Imposto.PIS.CST:=pis63;
          64: Imposto.PIS.CST:=pis64;
          65: Imposto.PIS.CST:=pis65;
          66: Imposto.PIS.CST:=pis66;
          67: Imposto.PIS.CST:=pis67;
          70: Imposto.PIS.CST:=pis70;
          71: Imposto.PIS.CST:=pis71;
          72: Imposto.PIS.CST:=pis72;
          73: Imposto.PIS.CST:=pis73;
          74: Imposto.PIS.CST:=pis74;
          75: Imposto.PIS.CST:=pis75;
          98: Imposto.PIS.CST:=pis98;
          99: Imposto.PIS.CST:=pis99;
          {$ENDREGION}
        end;
        Imposto.PIS.vBC :=FDM.TBNfceItensNCI_BASEPIS.AsExtended;
        Imposto.PIS.pPIS:=FDM.TBNfceItensNCI_ALIQPIS.AsExtended;
        Imposto.PIS.vPIS:=FDM.TBNfceItensNCI_VALORPIS.AsExtended;
        //Imposto.PIS.qBCProd
        //Imposto.PIS.vAliqProd
        {$ENDREGION}

        {$REGION 'COFINS - Cofins do produto'}
        case FDM.TBNfceItensNCI_CSTCOFINS.Value of
          {$REGION 'CST COFINS'}
          01: Imposto.COFINS.CST:=cof01;
          02: Imposto.COFINS.CST:=cof02;
          03: Imposto.COFINS.CST:=cof03;
          04: Imposto.COFINS.CST:=cof04;
          05: Imposto.COFINS.CST:=cof05;
          06: Imposto.COFINS.CST:=cof06;
          07: Imposto.COFINS.CST:=cof07;
          08: Imposto.COFINS.CST:=cof08;
          09: Imposto.COFINS.CST:=cof09;
          49: Imposto.COFINS.CST:=cof49;
          50: Imposto.COFINS.CST:=cof50;
          51: Imposto.COFINS.CST:=cof51;
          52: Imposto.COFINS.CST:=cof52;
          53: Imposto.COFINS.CST:=cof53;
          54: Imposto.COFINS.CST:=cof54;
          55: Imposto.COFINS.CST:=cof55;
          56: Imposto.COFINS.CST:=cof56;
          60: Imposto.COFINS.CST:=cof60;
          61: Imposto.COFINS.CST:=cof61;
          62: Imposto.COFINS.CST:=cof62;
          63: Imposto.COFINS.CST:=cof63;
          64: Imposto.COFINS.CST:=cof64;
          65: Imposto.COFINS.CST:=cof65;
          66: Imposto.COFINS.CST:=cof66;
          67: Imposto.COFINS.CST:=cof67;
          70: Imposto.COFINS.CST:=cof70;
          71: Imposto.COFINS.CST:=cof71;
          72: Imposto.COFINS.CST:=cof72;
          73: Imposto.COFINS.CST:=cof73;
          74: Imposto.COFINS.CST:=cof74;
          75: Imposto.COFINS.CST:=cof75;
          98: Imposto.COFINS.CST:=cof98;
          99: Imposto.COFINS.CST:=cof99;
          {$ENDREGION}
        end;

        Imposto.COFINS.vBC     :=FDM.TBNfceItensNCI_BASECOFINS.AsExtended;
        Imposto.COFINS.pCOFINS :=FDM.TBNfceItensNCI_ALIQCOFINS.AsExtended;
        Imposto.COFINS.vCOFINS :=FDM.TBNfceItensNCI_VALORCOFINS.AsExtended;
        //Imposto.COFINS.vBCProd
        //Imposto.COFINS.vAliqProd
        //Imposto.COFINS.qBCProd
        {$ENDREGION}

        Imposto.vTotTrib  :=FDM.TBNfceItensNCI_VALORTRIBUTOS.AsExtended;

        //Reforma tributária.
        {$REGION 'IS'}
        Imposto.ISel.CSTIS       :=FDM.TBNfceItensNCI_CSTIS.Value; //cstis000; //cstisNenhum, cstis000
        Imposto.ISel.cClassTribIS:=FDM.TBNfceItensNCI_CLASSTRIBIS.Value; //ctis000001; //ctisNenhum, ctis000001
        Imposto.ISel.vBCIS       :=FDM.TBNfceItensNCI_BASEIS.AsExtended;
        Imposto.ISel.pIS         :=FDM.TBNfceItensNCI_ALIQIS.AsExtended;
        Imposto.ISel.adRemIS     :=FDM.TBNfceItensNCI_ALIQISESP.AsExtended; //??
        Imposto.ISel.uTrib       :=FDM.TBNfceItensNCI_UNIDADE.Value;
        Imposto.ISel.qTrib       :=FDM.TBNfceItensNCI_QUANTIDADE.AsExtended;
        Imposto.ISel.vIS         :=FDM.TBNfceItensNCI_VALORIS.AsExtended;
        {$ENDREGION}

        {$REGION 'IBSCBS'}
        case StrToInt(FDM.TBNfceItensNCI_CSTIBSCBS.Value) of
          000: Imposto.IBSCBS.CST:=cst000;
          010: Imposto.IBSCBS.CST:=cst010;
          011: Imposto.IBSCBS.CST:=cst011;
          200: Imposto.IBSCBS.CST:=cst200;
          220: Imposto.IBSCBS.CST:=cst220;
          221: Imposto.IBSCBS.CST:=cst221;
          222: Imposto.IBSCBS.CST:=cst222;
          400: Imposto.IBSCBS.CST:=cst400;
          410: Imposto.IBSCBS.CST:=cst410;
          510: Imposto.IBSCBS.CST:=cst510;
          515: Imposto.IBSCBS.CST:=cst515;
          550: Imposto.IBSCBS.CST:=cst550;
          620: Imposto.IBSCBS.CST:=cst620;
          800: Imposto.IBSCBS.CST:=cst800;
          810: Imposto.IBSCBS.CST:=cst810;
          811: Imposto.IBSCBS.CST:=cst811;
          820: Imposto.IBSCBS.CST:=cst820;
          830: Imposto.IBSCBS.CST:=cst830;
        end;
        Imposto.IBSCBS.cClassTrib                       :=FDM.TBNfceItensNCI_CLASSTRIBIBSCBS.Value;
        Imposto.IBSCBS.indDoacao                        :=tieNenhum;
        Imposto.IBSCBS.gIBSCBS.vBC                      :=FDM.TBNfceItensNCI_BASEIBSCBS.AsExtended;
        Imposto.IBSCBS.gIBSCBS.vIBS                     :=FDM.TBNfceItensNCI_VALORIBS.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gIBSUF.pIBSUF            :=FDM.TBNfceItensNCI_ALIQIBSUF.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gIBSUF.vIBSUF            :=FDM.TBNfceItensNCI_VALORIBSUF.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gIBSUF.gDif.pDif         :=FDM.TBNfceItensNCI_ALIQIBSUFDIF.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gIBSUF.gDif.vDif         :=FDM.TBNfceItensNCI_VALORIBSUFDIF.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gIBSUF.gDevTrib.vDevTrib :=FDM.TBNfceItensNCI_VALORIBSUFDEV.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gIBSUF.gRed.pRedAliq     :=FDM.TBNfceItensNCI_ALIQIBSUFRED.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gIBSUF.gRed.pAliqEfet    :=FDM.TBNfceItensNCI_ALIQIBSUFEFE.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gIBSMun.pIBSMun          :=FDM.TBNfceItensNCI_ALIQIBSMUN.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gIBSMun.vIBSMun          :=FDM.TBNfceItensNCI_VALORIBSMUN.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gIBSMun.gDif.pDif        :=FDM.TBNfceItensNCI_ALIQIBSMUNDIF.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gIBSMun.gDif.vDif        :=FDM.TBNfceItensNCI_VALORIBSMUNDIF.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gIBSMun.gDevTrib.vDevTrib:=FDM.TBNfceItensNCI_VALORIBSMUNDEV.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gIBSMun.gRed.pRedAliq    :=FDM.TBNfceItensNCI_ALIQIBSMUNRED.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gIBSMun.gRed.pAliqEfet   :=FDM.TBNfceItensNCI_ALIQIBSMUNEFE.AsExtended;

        Imposto.IBSCBS.gIBSCBS.gCBS.pCBS                :=FDM.TBNfceItensNCI_ALIQCBS.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gCBS.vCBS                :=FDM.TBNfceItensNCI_VALORCBS.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gCBS.gDif.pDif           :=FDM.TBNfceItensNCI_ALIQCBSDIF.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gCBS.gDif.vDif           :=FDM.TBNfceItensNCI_VALORCBSDIF.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gCBS.gDevTrib.vDevTrib   :=FDM.TBNfceItensNCI_VALORCBSDEV.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gCBS.gRed.pRedAliq       :=FDM.TBNfceItensNCI_ALIQCBSRED.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gCBS.gRed.pAliqEfet      :=FDM.TBNfceItensNCI_ALIQCBSEFE.AsExtended;

        if FDM.TBClassTribCLT_TRIBUTACAOREGULAR.Value='S' then
        begin
          Imposto.IBSCBS.gIBSCBS.gTribRegular.CSTReg            :=cst000;
          Imposto.IBSCBS.gIBSCBS.gTribRegular.cClassTribReg     :=''; //ct000001;
          Imposto.IBSCBS.gIBSCBS.gTribRegular.pAliqEfetRegIBSUF :=0;
          Imposto.IBSCBS.gIBSCBS.gTribRegular.vTribRegIBSUF     :=00;
          Imposto.IBSCBS.gIBSCBS.gTribRegular.pAliqEfetRegIBSMun:=0;
          Imposto.IBSCBS.gIBSCBS.gTribRegular.vTribRegIBSMun    :=00;
          Imposto.IBSCBS.gIBSCBS.gTribRegular.pAliqEfetRegCBS   :=0;
          Imposto.IBSCBS.gIBSCBS.gTribRegular.vTribRegCBS       :=0;
        end;

//        Imposto.IBSCBS.gIBSCBS.gIBSCredPres.cCredPres       :=cp01;
//        Imposto.IBSCBS.gIBSCBS.gIBSCredPres.pCredPres       :=5;
//        Imposto.IBSCBS.gIBSCBS.gIBSCredPres.vCredPres       :=100;
//        Imposto.IBSCBS.gIBSCBS.gIBSCredPres.vCredPresCondSus:=100;

//        Imposto.IBSCBS.gIBSCBS.gCBSCredPres.cCredPres       :=cp01;
//        Imposto.IBSCBS.gIBSCBS.gCBSCredPres.pCredPres       :=5;
//        Imposto.IBSCBS.gIBSCBS.gCBSCredPres.vCredPres       :=100;
//        Imposto.IBSCBS.gIBSCBS.gCBSCredPres.vCredPresCondSus:=100;

        Imposto.IBSCBS.gIBSCBS.gTribCompraGov.pAliqIBSUF :=FDM.TBNfceItensNCI_ALIQIBSUF.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gTribCompraGov.vTribIBSUF :=FDM.TBNfceItensNCI_VALORIBSUF.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gTribCompraGov.pAliqIBSMun:=FDM.TBNfceItensNCI_ALIQIBSMUN.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gTribCompraGov.vTribIBSMun:=FDM.TBNfceItensNCI_VALORIBSMUN.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gTribCompraGov.pAliqCBS   :=FDM.TBNfceItensNCI_ALIQCBS.AsExtended;
        Imposto.IBSCBS.gIBSCBS.gTribCompraGov.vTribCBS   :=FDM.TBNfceItensNCI_VALORCBS.AsExtended;

        //Imposto.IBSCBS.gIBSCBSMono.
        //Imposto.IBSCBS.gTransfCred.
        //Imposto.IBSCBS.gAjusteCompet.
        //Imposto.IBSCBS.gEstornoCred
//        Imposto.IBSCBS.gCredPresOper.vBCCredPres
//        Imposto.IBSCBS.gCredPresOper.cCredPres
//        Imposto.IBSCBS.gCredPresOper.gIBSCredPres.pCredPres
//        Imposto.IBSCBS.gCredPresOper.gIBSCredPres.vCredPres
//        Imposto.IBSCBS.gCredPresOper.gIBSCredPres.vCredPresCondSus
//        Imposto.IBSCBS.gCredPresOper.gCBSCredPres.pCredPres
//        Imposto.IBSCBS.gCredPresOper.gCBSCredPres.vCredPres
//        Imposto.IBSCBS.gCredPresOper.gCBSCredPres.vCredPresCondSus

//        Imposto.IBSCBS.gCredPresIBSZFM.competApur
//        Imposto.IBSCBS.gCredPresIBSZFM.tpCredPresIBSZFM
//        Imposto.IBSCBS.gCredPresIBSZFM.vCredPresIBSZFM
        {$ENDREGION}

        pDevol:=0;
        vIPIDevol:=0;
        infAdProd:='';
        //obsCont.xCampo:='';
        //obsCont.xTexto:='';
        //obsFisco.xCampo:='';
        //obsFisco.xTexto:='';
        vItem:=FDM.TBNfceItensNCI_VALORTOTAL.AsExtended;
      end;

      FDM.TBNfceItens.Next;
    end;
    FDM.TBNfceItens.EnableControls;
    {$ENDREGION}

    {$REGION 'Total - Totais e Impostos'}
    {$REGION 'ICMS'}
    NFe.Total.ICMSTot.vBC          := FDM.TBNfceNFC_BASEICMS.AsExtended;
    NFe.Total.ICMSTot.vICMS        := FDM.TBNfceNFC_TOTALICMS.AsExtended;
    NFe.Total.ICMSTot.vICMSDeson   := 0;
    NFe.Total.ICMSTot.vFCPUFDest   := FDM.TBNfceNFC_TOTALFCP.AsExtended; //?
    NFe.Total.ICMSTot.vICMSUFDest  := FDM.TBNfceNFC_TOTALICMSUFDEST.AsExtended;
    NFe.Total.ICMSTot.vICMSUFRemet := FDM.TBNfceNFC_TOTALICMSUFREMET.AsExtended;
    NFe.Total.ICMSTot.vFCP         := FDM.TBNfceNFC_TOTALFCP.AsExtended;
    NFe.Total.ICMSTot.vBCST        := FDM.TBNfceNFC_BASEICMSST.AsExtended;
    NFe.Total.ICMSTot.vST          := FDM.TBNfceNFC_TOTALICMSST.AsExtended;
    NFe.Total.ICMSTot.vFCPST       := FDM.TBNfceNFC_TOTALFCPST.AsExtended;
    //NFe.Total.ICMSTot.vFCPSTRet
    NFe.Total.ICMSTot.vProd        := FDM.TBNfceNFC_TOTALPRODUTOS.AsExtended;
    NFe.Total.ICMSTot.vFrete       := FDM.TBNfceNFC_VALORFRETE.AsExtended;
    NFe.Total.ICMSTot.vSeg         := 0;
    NFe.Total.ICMSTot.vDesc        := FDM.TBNfceNFC_DESCVALOR.AsExtended;
    NFe.Total.ICMSTot.vII          := 0;
    NFe.Total.ICMSTot.vIPI         := 0; //nfce nao tem IPI. FDM.TBNfceNFC_TOTALIPI.AsExtended;
    NFe.Total.ICMSTot.vIPIDevol    := 0;
    NFe.Total.ICMSTot.vPIS         := FDM.TBNfceNFC_TOTALPIS.AsExtended;
    NFe.Total.ICMSTot.vCOFINS      := FDM.TBNfceNFC_TOTALCOFINS.AsExtended;
    NFe.Total.ICMSTot.vOutro       := FDM.TBNfceNFC_ACREVALOR.AsExtended;
    NFe.Total.ICMSTot.vNF          := FDM.TBNfceNFC_VALORTOTAL.AsExtended;
    NFe.Total.ICMSTot.vTotTrib     := FDM.TBNfceNFC_TOTALTRIBUTOS.AsExtended;
    //NFe.Total.ICMSTot.vICMSMono
    //NFe.Total.ICMSTot.vICMSMonoReten
    //NFe.Total.ICMSTot.vICMSMonoRet
    //NFe.Total.ICMSTot.qBCMono
    //NFe.Total.ICMSTot.qBCMonoReten
    //NFe.Total.ICMSTot.qBCMonoRet
    {$ENDREGION}

    {$REGION 'ISSQN'}
    NFe.Total.ISSQNtot.vServ   := 0;
    NFe.Total.ISSQNTot.vBC     := 0;
    NFe.Total.ISSQNTot.vISS    := 0;
    NFe.Total.ISSQNTot.vPIS    := 0;
    NFe.Total.ISSQNTot.vCOFINS := 0;
    //NFe.Total.ISSQNTot.dCompet
    //NFe.Total.ISSQNTot.vDeducao
    //NFe.Total.ISSQNTot.vOutro
    //NFe.Total.ISSQNTot.vDescIncond
    //NFe.Total.ISSQNTot.vDescCond
    //NFe.Total.ISSQNTot.vISSRet
    //NFe.Total.ISSQNTot.cRegTrib
    {$ENDREGION}

    NFe.Total.retTrib.vRetPIS   :=0;
    NFe.Total.retTrib.vRetCOFINS:=0;
    NFe.Total.retTrib.vRetCSLL  :=0;
    NFe.Total.retTrib.vBCIRRF   :=0;
    NFe.Total.retTrib.vIRRF     :=0;
    NFe.Total.retTrib.vBCRetPrev:=0;
    NFe.Total.retTrib.vRetPrev  :=0;

    {$REGION 'TOTAL - IS'}
    NFe.Total.ISTot.vIS:=FDM.TBNfceNFC_TOTALIS.AsExtended;
    {$ENDREGION}

    {$REGION 'TOTAL IBSCBS'}
    NFe.Total.IBSCBSTot.vBCIBSCBS               :=FDM.TBNfceNFC_BASEIBSCBS.AsExtended;
    NFe.Total.IBSCBSTot.gIBS.gIBSUFTot.vDif     :=FDM.TBNfceNFC_IBSUFDIFERIMENTO.AsExtended;
    NFe.Total.IBSCBSTot.gIBS.gIBSUFTot.vDevTrib :=FDM.TBNfceNFC_IBSUFDEVOLUCAO.AsExtended;
    NFe.Total.IBSCBSTot.gIBS.gIBSUFTot.vIBSUF   :=FDM.TBNfceNFC_IBSUFVALOR.AsExtended;
    NFe.Total.IBSCBSTot.gIBS.gIBSMunTot.vDif    :=FDM.TBNfceNFC_IBSMUNDIFERIMENTO.AsExtended;
    NFe.Total.IBSCBSTot.gIBS.gIBSMunTot.vDevTrib:=FDM.TBNfceNFC_IBSMUNDEVOLUCAO.AsExtended;
    NFe.Total.IBSCBSTot.gIBS.gIBSMunTot.vIBSMun :=FDM.TBNfceNFC_IBSMUNVALOR.AsExtended;
    NFe.Total.IBSCBSTot.gIBS.vIBS               :=FDM.TBNfceNFC_IBSVALOR.AsExtended;
    NFe.Total.IBSCBSTot.gIBS.vCredPres          :=FDM.TBNfceNFC_IBSCREDPRES.AsExtended;
    NFe.Total.IBSCBSTot.gIBS.vCredPresCondSus   :=FDM.TBNfceNFC_IBSCREDPRESSUS.AsExtended;

    NFe.Total.IBSCBSTot.gCBS.vDif               :=FDM.TBNfceNFC_CBSDIFERIMENTO.AsExtended;
    NFe.Total.IBSCBSTot.gCBS.vDevTrib           :=FDM.TBNfceNFC_CBSDEVOLUCAO.AsExtended;
    NFe.Total.IBSCBSTot.gCBS.vCBS               :=FDM.TBNfceNFC_CBSVALOR.AsExtended;
    NFe.Total.IBSCBSTot.gCBS.vCredPres          :=FDM.TBNfceNFC_CBSCREDPRES.AsExtended;
    NFe.Total.IBSCBSTot.gCBS.vCredPresCondSus   :=FDM.TBNfceNFC_CBSCREDPRESSUS.AsExtended;
    NFe.Total.IBSCBSTot.gMono.vIBSMono          :=FDM.TBNfceNFC_IBSMONO.AsExtended;
    NFe.Total.IBSCBSTot.gMono.vCBSMono          :=FDM.TBNfceNFC_CBSMONO.AsExtended;
    NFe.Total.IBSCBSTot.gMono.vIBSMonoReten     :=FDM.TBNfceNFC_IBSMONORETENCAO.AsExtended;
    NFe.Total.IBSCBSTot.gMono.vCBSMonoReten     :=FDM.TBNfceNFC_CBSMONORETENCAO.AsExtended;
    NFe.Total.IBSCBSTot.gMono.vIBSMonoRet       :=FDM.TBNfceNFC_IBSMONORETIDO.AsExtended;
    NFe.Total.IBSCBSTot.gMono.vCBSMonoRet       :=FDM.TBNfceNFC_CBSMONORETIDO.AsExtended;

    NFe.Total.IBSCBSTot.gEstornoCred.vIBSEstCred:=0;
    NFe.Total.IBSCBSTot.gEstornoCred.vCBSEstCred:=0;
    {$ENDREGION}

    NFe.Total.vNFTot:=FDM.TBNfceNFC_VALORTOTALRTC.AsExtended;

    {$ENDREGION}

//    0 - EMITENTE
//    1 - DEST/REM
//    2 - TERCEIROS
//    9 - SEM FRETE
    NFe.Transp.modFrete := mfSemFrete; // NFC-e não pode ter FRETE

    //NFe.Cobr

    {$REGION 'Pag - Dados do pagamento'}
    AbrirPagamentosNfce(FDM);
    FDM.TBNfcePagamentos.DisableControls;
    FDM.TBNfcePagamentos.First;
    while not FDM.TBNfcePagamentos.Eof do
    begin
      if FDM.TBNfcePagamentosNCP_VALOR.Value > 0 then
      begin
        with NFe.Pag.New do
        begin
          //indPag:=ipVista;
          tPag:=StrToFormaPagamento(OK,Copy(FDM.TBNfcePagamentosCPG_MEIOPAGAMENTO.Value,1,2)); // fpDinheiro;
          //xPag:=FDM.TBNfcePagamentosCPG_DESCRICAO.Value; nao permitida no cupom.
          vPag:=FDM.TBNfcePagamentosNCP_VALOR.AsExtended;
          tpIntegra:=StrTotpIntegra(OK,Copy(FDM.TBNfcePagamentosCPG_TIPOINTEGRACAO.Value,1,1)); // tiPagNaoIntegrado
          //CNPJ
          //tBand
          //cAut
          //dPag
          //CNPJPag
          //UFPag
          //CNPJReceb
          //idTermPag
        end;
      end;
      FDM.TBNfcePagamentos.Next;
    end;
    FDM.TBNfcePagamentos.EnableControls;
    NFe.Pag.vTroco:=FDM.TBNfceNFC_VALORTROCO.AsExtended;
    {$ENDREGION}

    //NFe.infIntermed
    //NFe.InfAdic
    //NFe.exporta
    //NFe.compra
    //NFe.cana
    //NFe.infNFeSupl
    //NFe.signature
    //NFe.procNFe

    {$REGION 'infRespTec - Responsavel Tecnico'}
    NFe.infRespTec.CNPJ:=RespTecCNPJ;
    NFe.infRespTec.xContato:=RespTecContato;
    NFe.infRespTec.email:=RespTecEmail;
    NFe.infRespTec.fone:=RespTecFone;
    //NFe.infRespTec.idCSRT
    //NFe.infRespTec.hashCSRT
    {$ENDREGION}

    //NFe.agropecuario

    // Informações do QR Code
    //NFe.infNFeSupl.qrCode:='...'; // Aqui deve ser gerado conforme regras da NFC-e
  end;
end;

procedure TNfceEmissorACBr.RetornoEnvio(var R: TNfceRetorno; const Erro, Arquivo: String);
//le o retorno do Enviar (FinalizarVenda do FormNfcePagamento do Firenet). Autorizada: grava o -procNFCe.xml.
begin
  R.CStat:=ACBr.WebServices.Enviar.cStat;
  R.XMotivo:=ACBr.WebServices.Enviar.xMotivo;
  if ACBr.CstatConfirmada(R.CStat) then
  begin
    R.Autorizada:=True;
    R.Protocolo:=ACBr.WebServices.Enviar.Protocolo;
    R.DhRecbto:=DateTimeToStr(ACBr.WebServices.Enviar.dhRecbto);
    if ACBr.NotasFiscais.Count>0 then
    begin
      R.QRCode:=ACBr.NotasFiscais.Items[0].NFe.infNFeSupl.qrCode;
      ACBr.NotasFiscais.Items[0].GravarXML(ExtractFileName(Arquivo)+'-procNFCe.xml',ExtractFilePath(Arquivo));
    end;
  end else
  if (FErroInterno<>0) or ((R.CStat=0) and (Erro<>'')) then
  R.ErroComunicacao:=True;

  R.Log:='tpAmb: '+TpAmbToStr(ACBr.WebServices.Enviar.TpAmb)+#13#10+
         'verAplic: '+ACBr.WebServices.Enviar.verAplic+#13#10+
         'cStat: '+R.CStat.ToString+#13#10+
         'cUF: '+ACBr.WebServices.Enviar.cUF.ToString+#13#10+
         'xMotivo: '+R.XMotivo+#13#10+
         'Protocolo: '+R.Protocolo;
  if FErroInterno<>0 then R.Log:=R.Log+#13#10+'Erro de comunicação: '+FErroInterno.ToString+' '+FErroURL;
  if Erro<>'' then R.Log:=R.Log+#13#10+'Erro: '+Erro;
  if R.XMotivo='' then R.XMotivo:=Erro;
end;

function TNfceEmissorACBr.Enviar: TNfceRetorno;
var
  Arquivo, Erro: String;
begin
  Result.Limpar;
  Configurar(FDM.TBNfceNFC_TIPOEMISSAO.Value);
  Alimentar;
  ACBr.NotasFiscais.Assinar;
  Result.QRCode:=ACBr.NotasFiscais.Items[0].NFe.infNFeSupl.qrCode;
  Arquivo:=Pasta(FDM.TBNfceNFC_DTEMISSAO.Value)+FDM.TBNfceNFC_CHAVEACESSO.Value;
  ACBr.NotasFiscais.Items[0].GravarXML(ExtractFileName(Arquivo)+'-NFCe.xml',ExtractFilePath(Arquivo)); //xml sem o protocolo de autorizacao.

  Erro:='';
  try
    ACBr.Enviar(1,False,True);
  except on ex:Exception do
    Erro:=ex.Message;
  end;
  RetornoEnvio(Result,Erro,Arquivo);
end;

function TNfceEmissorACBr.GerarOffline(const Justificativa: String; Entrada: TDateTime): TNfceRetorno;
//EmitirOffline do FormNfcePagamento do Firenet: tpEmis 9 (vem da chave/NFC_TIPOEMISSAO), dhCont e xJust; so assina e grava.
var Arquivo: String;
begin
  Result.Limpar;
  Configurar('9');
  Alimentar;
  ACBr.NotasFiscais.Items[0].NFe.Ide.tpEmis:=teOffLine;
  ACBr.NotasFiscais.Items[0].NFe.Ide.dhCont:=Entrada;
  ACBr.NotasFiscais.Items[0].NFe.Ide.xJust:=Justificativa;
  ACBr.NotasFiscais.Assinar;
  Arquivo:=Pasta(FDM.TBNfceNFC_DTEMISSAO.Value)+FDM.TBNfceNFC_CHAVEACESSO.Value;
  ACBr.NotasFiscais.Items[0].GravarXML(ExtractFileName(Arquivo)+'-NFCe.xml',ExtractFilePath(Arquivo));
  Result.QRCode:=ACBr.NotasFiscais.Items[0].NFe.infNFeSupl.qrCode;
  Result.XMotivo:='NFC-e emitida em contingência off-line.';
  Result.Log:='Emitida em contingência off-line (tpEmis 9).'+#13#10+'Entrada em contingência: '+DateTimeToStr(Entrada)+#13#10+
              'Justificativa: '+Justificativa;
end;

function TNfceEmissorACBr.TransmitirOffline(Emissao: TDate; const Chave: String): TNfceRetorno;
var Arquivo, Erro: String;
begin
  Result.Limpar;
  Configurar('9');
  Arquivo:=Pasta(Emissao)+Chave;
  if not FileExists(Arquivo+'-NFCe.xml') then
  raise Exception.Create('O XML da NFC-e emitida off-line não foi encontrado: '+ExtractFileName(Arquivo)+'-NFCe.xml');
  ACBr.NotasFiscais.LoadFromFile(Arquivo+'-NFCe.xml');
  Erro:='';
  try
    ACBr.Enviar(1,False,True);
  except on ex:Exception do
    Erro:=ex.Message;
  end;
  RetornoEnvio(Result,Erro,Arquivo);
end;

function TNfceEmissorACBr.Consultar(Emissao: TDate; const Chave: String): TNfceRetorno;
//ConsultarNFCePelaChaveDeAcesso1Click do FormNfce do Firenet. Com o -NFCe.xml na pasta, a nota e carregada para o ACBr juntar o
//protocolo e gravar o -procNFCe.xml (se ainda nao existir).
var Arquivo, Erro: String;
begin
  Result.Limpar;
  Configurar('1');
  Arquivo:=Pasta(Emissao)+Chave;
  if FileExists(Arquivo+'-NFCe.xml') then
  ACBr.NotasFiscais.LoadFromFile(Arquivo+'-NFCe.xml');
  Erro:='';
  try
    ACBr.WebServices.Consulta.NFeChave:=Chave;
    ACBr.WebServices.Consulta.Executar;
  except on ex:Exception do
    Erro:=ex.Message;
  end;
  Result.CStat:=ACBr.WebServices.Consulta.cStat;
  Result.XMotivo:=ACBr.WebServices.Consulta.XMotivo;
  Result.Protocolo:=ACBr.WebServices.Consulta.Protocolo;
  if ACBr.WebServices.Consulta.DhRecbto>0 then
  Result.DhRecbto:=DateTimeToStr(ACBr.WebServices.Consulta.DhRecbto);
  Result.Autorizada:=Result.CStat in [100,150];
  if (Result.CStat=0) and (Erro<>'') then Result.ErroComunicacao:=True;
  if Result.Autorizada and (ACBr.NotasFiscais.Count>0) then
  begin
    Result.QRCode:=ACBr.NotasFiscais.Items[0].NFe.infNFeSupl.qrCode;
    if not FileExists(Arquivo+'-procNFCe.xml') then
    ACBr.NotasFiscais.Items[0].GravarXML(ExtractFileName(Arquivo)+'-procNFCe.xml',ExtractFilePath(Arquivo));
  end;
  Result.Log:='Data/Hora: '+Result.DhRecbto+#13#10+
              'Protocolo: '+Result.Protocolo+#13#10+
              'Motivo: '+Result.XMotivo+#13#10+
              'cStat: '+Result.CStat.ToString;
  if Erro<>'' then Result.Log:=Result.Log+#13#10+'Erro: '+Erro;
  if Result.XMotivo='' then Result.XMotivo:=Erro;
end;

function TNfceEmissorACBr.Cancelar(Emissao: TDate; const Chave, Protocolo, Justificativa: String): TNfceRetorno;
//CancelarCupom1Click do FormNfceCaixa do Firenet: evento de cancelamento (135, 136 ou 155 = registrado).
var Arquivo, Erro: String;
begin
  Result.Limpar;
  Configurar('1');
  Arquivo:=Pasta(Emissao)+Chave;
  if FileExists(Arquivo+'-procNFCe.xml') then
  ACBr.NotasFiscais.LoadFromFile(Arquivo+'-procNFCe.xml');
  ACBr.EventoNFe.Evento.Clear;
  ACBr.EventoNFe.idLote:=1;
  with ACBr.EventoNFe.Evento.New do
  begin
    infEvento.chNFe:=Chave;
    infEvento.CNPJ:=SoDigitos(FDM.TBEmpresaEMP_CNPJ.Value);
    infEvento.dhEvento:=Now;
    infEvento.tpEvento:=teCancelamento;
    infEvento.detEvento.xJust:=Justificativa;
    infEvento.detEvento.nProt:=Protocolo;
  end;
  Erro:='';
  try
    ACBr.EnviarEvento(1);
  except on ex:Exception do
    Erro:=ex.Message;
  end;
  if ACBr.WebServices.EnvEvento.EventoRetorno.retEvento.Count>0 then
  with ACBr.WebServices.EnvEvento.EventoRetorno.retEvento.Items[0].RetInfEvento do
  begin
    Result.CStat:=cStat;
    Result.XMotivo:=xMotivo;
    Result.Protocolo:=nProt;
    if dhRegEvento>0 then Result.DhRecbto:=DateTimeToStr(dhRegEvento);
    Result.Autorizada:=cStat in [135,136,155];
    if Result.Autorizada then
    TFile.WriteAllText(Arquivo+'-procCancNFCe.xml',XML,TEncoding.UTF8);
  end;
  if (Result.CStat=0) and ((Erro<>'') or (FErroInterno<>0)) then Result.ErroComunicacao:=True;
  Result.Log:='Protocolo: '+Result.Protocolo+#13#10+'Data/Hora: '+Result.DhRecbto+#13#10+'cStat: '+Result.CStat.ToString+#13#10+
              'Motivo: '+Result.XMotivo;
  if Erro<>'' then Result.Log:=Result.Log+#13#10+'Erro: '+Erro;
  if Result.XMotivo='' then Result.XMotivo:=Erro;
end;

function TNfceEmissorACBr.Inutilizar(Emissao: TDate; const ArquivoBase: String; Modelo, Serie, NumeroInicial, NumeroFinal: Integer;
  const Justificativa: String): TNfceRetorno;
//InutilizarNFCe1Click do FormNfce do Firenet: 102 = inutilizada; 563 = ja havia o pedido (tratado como inutilizada, como no Firenet).
var
  Erro: String;
  A, M, D: Word;
begin
  Result.Limpar;
  Configurar('1');
  DecodeDate(Emissao,A,M,D);
  Erro:='';
  try
    ACBr.WebServices.Inutiliza(SoDigitos(FDM.TBEmpresaEMP_CNPJ.Value),Justificativa,A,Modelo,Serie,NumeroInicial,NumeroFinal);
  except on ex:Exception do
    Erro:=ex.Message;
  end;
  Result.CStat:=ACBr.WebServices.Inutilizacao.cStat;
  Result.XMotivo:=ACBr.WebServices.Inutilizacao.xMotivo;
  Result.Protocolo:=ACBr.WebServices.Inutilizacao.Protocolo;
  if ACBr.WebServices.Inutilizacao.dhRecbto>0 then
  Result.DhRecbto:=DateTimeToStr(ACBr.WebServices.Inutilizacao.dhRecbto);
  Result.Autorizada:=(Result.CStat=102) or (Result.CStat=563); //563 passa de 255 (limite do set).
  if Result.Autorizada and (ACBr.WebServices.Inutilizacao.XML_ProcInutNFe<>'') then
  TFile.WriteAllText(Pasta(Emissao)+ArquivoBase+'-procInutNFCe.xml',ACBr.WebServices.Inutilizacao.XML_ProcInutNFe,TEncoding.UTF8);
  if (Result.CStat=0) and ((Erro<>'') or (FErroInterno<>0)) then Result.ErroComunicacao:=True;
  Result.Log:='tpAmb: '+TpAmbToStr(ACBr.WebServices.Inutilizacao.tpAmb)+#13#10+
              'cStat: '+Result.CStat.ToString+#13#10+
              'xMotivo: '+Result.XMotivo+#13#10+
              'Modelo: '+Modelo.ToString+#13#10+
              'Serie: '+Serie.ToString+#13#10+
              'NumeroInicial: '+NumeroInicial.ToString+#13#10+
              'NumeroFinal: '+NumeroFinal.ToString+#13#10+
              'dhRecbto: '+Result.DhRecbto+#13#10+
              'Protocolo: '+Result.Protocolo;
  if Erro<>'' then Result.Log:=Result.Log+#13#10+'Erro: '+Erro;
  if Result.XMotivo='' then Result.XMotivo:=Erro;
end;

function TNfceEmissorACBr.StatusServico: TNfceRetorno;
//ConsultarStatusDoServico1Click do FormNfce do Firenet.
var Erro: String;
begin
  Result.Limpar;
  Configurar('1');
  Erro:='';
  try
    ACBr.WebServices.StatusServico.Executar;
  except on ex:Exception do
    Erro:=ex.Message;
  end;
  Result.CStat:=ACBr.WebServices.StatusServico.cStat;
  Result.XMotivo:=ACBr.WebServices.StatusServico.xMotivo;
  Result.Autorizada:=Result.CStat=107; //servico em operacao.
  if (Result.CStat=0) and (Erro<>'') then Result.ErroComunicacao:=True;
  Result.Log:='tpAmb: '+TpAmbToStr(ACBr.WebServices.StatusServico.tpAmb)+#13#10+
              'verAplic: '+ACBr.WebServices.StatusServico.verAplic+#13#10+
              'cStat: '+Result.CStat.ToString+#13#10+
              'xMotivo: '+Result.XMotivo+#13#10+
              'cUF: '+ACBr.WebServices.StatusServico.cUF.ToString+#13#10+
              'dhRecbto: '+DateTimeToStr(ACBr.WebServices.StatusServico.dhRecbto)+#13#10+
              'tMed: '+ACBr.WebServices.StatusServico.TMed.ToString+#13#10+
              'xObs: '+ACBr.WebServices.StatusServico.xObs;
  if Erro<>'' then Result.Log:=Result.Log+#13#10+'Erro: '+Erro;
  if Result.XMotivo='' then Result.XMotivo:=Erro;
end;

end.
