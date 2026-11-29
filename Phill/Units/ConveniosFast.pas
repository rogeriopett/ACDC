//Atualizacoes:
//2026.11.28 - Copiado do Firenet (relatorio de convenios para o Angus): DataModFirenet no lugar do DataMod; a logo vem do CarregarLogoSVGFast chamado pela rota.
unit ConveniosFast;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Data.DB, frxClass, frxDBSet, frxExportPDF,
  frxExportXLSX, frxExportBaseDialog, frxExportCSV, Vcl.StdCtrls,
  FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Param,
  FireDAC.Stan.Error, FireDAC.DatS, FireDAC.Phys.Intf, FireDAC.DApt.Intf,
  FireDAC.Stan.Async, FireDAC.DApt, FireDAC.Comp.DataSet, FireDAC.Comp.Client,
  frCoreClasses;

type
  TFormConveniosFast = class(TForm)
    Memo1: TMemo;
    frxCSVExport1: TfrxCSVExport;
    frxXLSXExport1: TfrxXLSXExport;
    frxPDFExport1: TfrxPDFExport;
    frxDBDataset1: TfrxDBDataset;
    frxReport1: TfrxReport;
    TR01: TFDTransaction;
    QY01: TFDQuery;
  private
    { Private declarations }
  public
    { Public declarations }
  end;

var
  FormConveniosFast: TFormConveniosFast;

implementation

{$R *.dfm}

uses DataModFirenet;

end.
