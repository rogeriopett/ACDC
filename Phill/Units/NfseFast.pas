//Atualizacoes:
//2026.12.11 - Copiado do Firenet (DANFSE e relatorio do FormNfse para o Angus): DataModFirenet no lugar do DataMod; as logos
//             (empresa e NFS-e nacional) sao carregadas pelo NfseImpressao, nao pelo script; as queries sao ligadas na conexao da
//             requisicao (CriarFormNfseFast); frxBarcode2D no uses (QR Code do DANFSE nacional, frxReport3).
unit NfseFast;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, frxExportPDF, frxExportXLSX, frxClass, frxExportBaseDialog,
  frxExportCSV, Vcl.StdCtrls, Data.DB, frxDBSet, FireDAC.Stan.Intf,
  FireDAC.Stan.Option, FireDAC.Stan.Param, FireDAC.Stan.Error, FireDAC.DatS,
  FireDAC.Phys.Intf, FireDAC.DApt.Intf, FireDAC.Stan.Async, FireDAC.DApt,
  FireDAC.Comp.DataSet, FireDAC.Comp.Client, frCoreClasses, frxBarcode2D;

type
  TFormNfseFast = class(TForm)
    frxReport2: TfrxReport;
    frxDBDataset2: TfrxDBDataset;
    Memo1: TMemo;
    frxCSVExport1: TfrxCSVExport;
    frxXLSXExport1: TfrxXLSXExport;
    frxPDFExport1: TfrxPDFExport;
    frxReport1: TfrxReport;
    frxDBDataset1: TfrxDBDataset;
    DS01: TDataSource;
    frxDBDataset1a: TfrxDBDataset;
    TR01: TFDTransaction;
    QY01: TFDQuery;
    QY02: TFDQuery;
    TR02: TFDTransaction;
    TR01a: TFDTransaction;
    QY01a: TFDQuery;
    frxReport3: TfrxReport;
    frxDBDataset3: TfrxDBDataset;
    DS03: TDataSource;
    frxDBDataset3a: TfrxDBDataset;
    TR03: TFDTransaction;
    QY03: TFDQuery;
    TR03a: TFDTransaction;
    QY03a: TFDQuery;
  private
    { Private declarations }
  public
    { Public declarations }
  end;

var
  FormNfseFast: TFormNfseFast;

implementation

{$R *.dfm}

uses DataModFirenet;

end.
