//Atualizacoes:
//2026.12.11 - Copiado do Firenet (DANFCE e relatorios do FormNfce para o Angus): DataModFirenet no lugar do DataMod; sem o
//             ACBrPosPrinter (ESC/POS) e sem as rotinas do form: o NfceImpressao alimenta o relatorio; a logo da empresa e carregada pelo
//             NfceImpressao (CarregarLogoSVGFast), nao pelo script; as queries sao ligadas na conexao da requisicao.
unit NfceFast;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, FireDAC.Stan.Intf, FireDAC.Stan.Option,
  FireDAC.Stan.Param, FireDAC.Stan.Error, FireDAC.DatS, FireDAC.Phys.Intf,
  FireDAC.DApt.Intf, FireDAC.Stan.Async, FireDAC.DApt, Data.DB,
  FireDAC.Comp.Client, FireDAC.Comp.DataSet, frxClass, frxDBSet, frCoreClasses,
  frxExportCSV, frxExportXLSX, frxExportBaseDialog, frxExportPDF, Vcl.StdCtrls,
  Datasnap.DBClient, frxBarcode2D;

type
  TFormNfceFast = class(TForm)
    frxReport1: TfrxReport;
    frxDBDataset1: TfrxDBDataset;
    QY01: TFDQuery;
    TR01: TFDTransaction;
    QY01a: TFDQuery;
    TR01a: TFDTransaction;
    DS01: TDataSource;
    frxDBDataset1a: TfrxDBDataset;
    QY01b: TFDQuery;
    TR01b: TFDTransaction;
    frxDBDataset1b: TfrxDBDataset;
    Memo1: TMemo;
    frxPDFExport1: TfrxPDFExport;
    frxXLSXExport1: TfrxXLSXExport;
    frxCSVExport1: TfrxCSVExport;
    frxReport2: TfrxReport;
    frxDBDataset2: TfrxDBDataset;
    QY02: TFDQuery;
    TR02: TFDTransaction;
    frxReport3: TfrxReport;
    frxDBDataset3: TfrxDBDataset;
    frxReport4: TfrxReport;
    frxDBDataset4: TfrxDBDataset;
    frxDBDataset4a: TfrxDBDataset;
    DS04: TDataSource;
    frxReport5: TfrxReport;
    frxDBDataset5: TfrxDBDataset;
    frxReport6: TfrxReport;
    frxDBDataset6: TfrxDBDataset;
    frxReport7: TfrxReport;
    frxDBDataset7: TfrxDBDataset;
    TBNfce: TClientDataSet;
    TBNfceDE: TIntegerField;
    TBNfceATE: TIntegerField;
    TBNfceQUANTIDADE: TIntegerField;
    frxReport8: TfrxReport;
    frxDBDataset8: TfrxDBDataset;
    frxReport9: TfrxReport;
    frxDBDataset9: TfrxDBDataset;
    TR09: TFDTransaction;
    QY09: TFDQuery;
    QY03: TFDQuery;
    TR03: TFDTransaction;
    QY04: TFDQuery;
    TR04: TFDTransaction;
    Qy04a: TFDQuery;
    TR04a: TFDTransaction;
    TR05: TFDTransaction;
    QY05: TFDQuery;
    TR06: TFDTransaction;
    QY06: TFDQuery;
    TR07: TFDTransaction;
    QY07: TFDQuery;
    QY07DE: TLargeintField;
    QY07ATE: TLargeintField;
    QY07a: TFDQuery;
    TR07a: TFDTransaction;
    QY08: TFDQuery;
    TR08: TFDTransaction;
    TBXmls: TClientDataSet;
    TBXmlsNFC_CHAVEACESSO: TStringField;
    TBXmlsNFC_CODIGO: TIntegerField;
    TBXmlsNFC_DTEMISSAO: TDateField;
    TBXmlsNFC_STATUS: TStringField;
    TBXmlsNFC_VALORTOTAL: TBCDField;
    TBXmlsTOTALXML: TBCDField;
    TBXmlsTOTAL: TStringField;
    TBXmlsARQUIVO: TStringField;
    frxReport10: TfrxReport;
    frxDBDataset10: TfrxDBDataset;
    TR10: TFDTransaction;
    QY10: TFDQuery;
    TR10a: TFDTransaction;
    QY10a: TFDQuery;
    frxDBDataset10a: TfrxDBDataset;
    TR10b: TFDTransaction;
    QY10b: TFDQuery;
    frxDBDataset10b: TfrxDBDataset;
    DS10: TDataSource;
    MemoPrint: TMemo;
    QY10aNCI_CODIGO: TIntegerField;
    QY10aNCI_PRODUTO: TIntegerField;
    QY10aNCI_DESCRICAO: TStringField;
    QY10aNCI_QUANTIDADE: TFMTBCDField;
    QY10aNCI_SEQUENCIA: TIntegerField;
    QY10aNCI_UNIDADE: TStringField;
    QY10aNCI_VALORTOTAL: TFMTBCDField;
    QY10aNCI_VALORUNIT: TFMTBCDField;
    QY10aCODIGOITEM: TStringField;
    QY10NFC_CEP: TStringField;
    QY10NFC_CHAVEACESSO: TStringField;
    QY10NFC_CIDADE: TStringField;
    QY10NFC_CLIENTE: TIntegerField;
    QY10NFC_CODIGO: TIntegerField;
    QY10NFC_CPF: TStringField;
    QY10NFC_DESCVALOR: TFMTBCDField;
    QY10NFC_ENDERECO: TStringField;
    QY10NFC_ESTADO: TStringField;
    QY10NFC_FONE1: TStringField;
    QY10NFC_NOME: TStringField;
    QY10NFC_NUMERO: TStringField;
    QY10NFC_PROTOCOLO: TStringField;
    QY10NFC_QRCODE: TStringField;
    QY10NFC_TOTALPRODUTOS: TFMTBCDField;
    QY10NFC_TOTALTRIBUTOS: TFMTBCDField;
    QY10NFC_VALORFRETE: TFMTBCDField;
    QY10NFC_VALORRECEBIDO: TFMTBCDField;
    QY10NFC_VALORTOTAL: TFMTBCDField;
    QY10NFC_VALORTROCO: TFMTBCDField;
    QY10NFC_VENDEDOR: TIntegerField;
    QY10NFC_ACREVALOR: TFMTBCDField;
    QY10bNCP_VALOR: TFMTBCDField;
    QY10bCPG_DESCRICAO: TStringField;
    QY10NFC_SERIE: TIntegerField;
    QY10NFC_PROTOCOLODH: TStringField;
    QY10NFC_BAIRRO: TStringField;
    QY10NFC_COMPLEMENTO: TStringField;
    QY10VEN_NOME: TStringField;
    QY10NFC_CONTINGENCIA: TStringField;
  private
    { Private declarations }
  public
    { Public declarations }
  end;

var
  FormNfceFast: TFormNfceFast;

implementation

{$R *.dfm}

end.
