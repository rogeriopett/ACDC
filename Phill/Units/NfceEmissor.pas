//Atualizacoes:
//2026.12.11 - Criada: base dos emissores da NFC-e (TNfceEmissor) e o retorno comum (TNfceRetorno). Agora o emissor e o ACBr
//             (NfceEmissorACBr); a FlexDocs entra depois, numa unit propria (NfceEmissorFlexDocs), trocada na CriarEmissorNfce.
//2026.12.11 - NfceEmissorFlexDocs (NFe_Util da FlexDocs) no uses: a troca do emissor e so a linha do Result na CriarEmissorNfce.
unit NfceEmissor;

//##############################################################################
// Quem usa (caixa, contingencias, cancelamento) so fala com o TNfceEmissor:  //
// nada fora das units NfceEmissorXxx conhece o ACBr ou a NFe_Util.           //
// Contrato:                                                                  //
// - antes de chamar Enviar/GerarOffline: DM.TBNfce na nota (AbrirNfce) com   //
//   a empresa e os parametros abertos (AbrirEmpresaParametros);              //
// - o emissor monta a NFC-e pelos dados da TBNfce, TBNfceItens e            //
//   TBNfcePagamentos (ele mesmo abre itens e pagamentos) e grava os XMLs na  //
//   pasta da NFC-e (PastaNfce): <chave>-NFCe.xml (assinado),                 //
//   <chave>-procNFCe.xml (autorizado), <chave>-procCancNFCe.xml e            //
//   <chave>-procInutNFCe.xml;                                                //
// - o emissor NAO grava nada na base: quem chama grava protocolo, status,   //
//   QR Code e log com o que vem no TNfceRetorno;                             //
// - ErroComunicacao=True quando a SEFAZ nao respondeu (timeout, sem rede):   //
//   e o caso de entrar em contingencia off-line.                             //
//##############################################################################

interface

uses System.SysUtils, DataModFirenet;

type
  TNfceRetorno = record
    Autorizada: Boolean;       //cStat 100/150 no envio ou na consulta; 135/136/155 no cancelamento; 102 na inutilizacao.
    ErroComunicacao: Boolean;  //sem resposta da SEFAZ.
    CStat: Integer;
    XMotivo: String;
    Protocolo: String;
    DhRecbto: String;          //data e hora do protocolo, como texto (dd/mm/aaaa hh:mm:ss).
    QRCode: String;
    Log: String;               //texto para o NFCELOGS e para a tela.
    procedure Limpar;
  end;

  TNfceEmissor = class
  protected
    FDM: TDMFirenet;
    FEmpresa: String;
  public
    constructor Create(ADM: TDMFirenet; const AEmpresa: String); virtual;
    //nota atual da TBNfce: monta, assina, grava o <chave>-NFCe.xml e envia (sincrono). Autorizada: grava o -procNFCe.xml.
    function Enviar: TNfceRetorno; virtual; abstract;
    //nota atual da TBNfce em contingencia off-line (tpEmis 9): monta, assina e grava o <chave>-NFCe.xml, sem enviar.
    function GerarOffline(const Justificativa: String; Entrada: TDateTime): TNfceRetorno; virtual; abstract;
    //transmite o <chave>-NFCe.xml ja assinado (emitido off-line). Autorizada: grava o -procNFCe.xml.
    function TransmitirOffline(Emissao: TDate; const Chave: String): TNfceRetorno; virtual; abstract;
    //consulta pela chave; com o <chave>-NFCe.xml na pasta e a nota autorizada, grava o -procNFCe.xml.
    function Consultar(Emissao: TDate; const Chave: String): TNfceRetorno; virtual; abstract;
    //evento de cancelamento (cStat 135/136/155 = cancelada); grava o -procCancNFCe.xml.
    function Cancelar(Emissao: TDate; const Chave, Protocolo, Justificativa: String): TNfceRetorno; virtual; abstract;
    //inutilizacao da faixa (cStat 102); grava o <ArquivoBase>-procInutNFCe.xml.
    function Inutilizar(Emissao: TDate; const ArquivoBase: String; Modelo, Serie, NumeroInicial, NumeroFinal: Integer;
      const Justificativa: String): TNfceRetorno; virtual; abstract;
    function StatusServico: TNfceRetorno; virtual; abstract;
  end;

//cria o emissor usado pelo Phill. Para trocar de emissor (ACBr ou FlexDocs), comente uma linha do Result e descomente a outra.
function CriarEmissorNfce(DM: TDMFirenet; const Empresa: String): TNfceEmissor;

const
  //responsavel tecnico (infRespTec), os mesmos do MontarRespTecnico da NF-e do Phill (a TBEmpresa do Phill nao tem os EMP_NOSSO*).
  RespTecCNPJ='12843516000187';
  RespTecContato='ROGERIO PETT';
  RespTecEmail='rogeriopett@gmail.com';
  RespTecFone='47991963060';
  VersaoProcesso='ANGUS';

implementation
uses NfceEmissorACBr, NfceEmissorFlexDocs;

procedure TNfceRetorno.Limpar;
begin
  Autorizada:=False;
  ErroComunicacao:=False;
  CStat:=0;
  XMotivo:='';
  Protocolo:='';
  DhRecbto:='';
  QRCode:='';
  Log:='';
end;

constructor TNfceEmissor.Create(ADM: TDMFirenet; const AEmpresa: String);
begin
  inherited Create;
  FDM:=ADM;
  FEmpresa:=AEmpresa;
end;

function CriarEmissorNfce(DM: TDMFirenet; const Empresa: String): TNfceEmissor;
begin
  //Result:=TNfceEmissorACBr.Create(DM,Empresa);
  Result:=TNfceEmissorFlexDocs.Create(DM,Empresa);
end;

end.
