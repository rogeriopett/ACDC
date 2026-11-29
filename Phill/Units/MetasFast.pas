//Atualizacoes:
//2026.11.29 - Copiado do Firenet (relatorios para o Angus): DataModFirenet no lugar do DataMod; a logo vem do CarregarLogoSVGFast chamado pela rota.
unit MetasFast;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, frxExportCSV, frxExportXLSX,
  frxClass, frxExportBaseDialog, frxExportPDF, Data.DB, frxDBSet, FireDAC.Stan.Intf,
  FireDAC.Stan.Option, FireDAC.Stan.Param, FireDAC.Stan.Error, FireDAC.DatS,
  FireDAC.Phys.Intf, FireDAC.DApt.Intf, FireDAC.Stan.Async, FireDAC.DApt,
  FireDAC.Comp.DataSet, FireDAC.Comp.Client, frCoreClasses;

type
  TFormMetasFast = class(TForm)
    frxReport1: TfrxReport;
    frxDBDataset1: TfrxDBDataset;
    frxPDFExport1: TfrxPDFExport;
    frxXLSXExport1: TfrxXLSXExport;
    frxCSVExport1: TfrxCSVExport;
    Memo1: TMemo;
    frxReport2: TfrxReport;
    frxDBDataset2: TfrxDBDataset;
    frxDBDataset2a: TfrxDBDataset;
    frxDBDataset2b: TfrxDBDataset;
    DS02: TDataSource;
    TR01: TFDTransaction;
    QY01: TFDQuery;
    TR02: TFDTransaction;
    QY02: TFDQuery;
    TR02a: TFDTransaction;
    QY02a: TFDQuery;
    TR02b: TFDTransaction;
    QY02b: TFDQuery;
  private
    { Private declarations }
  public
    { Public declarations }
  end;

var
  FormMetasFast: TFormMetasFast;

implementation

{$R *.dfm}

uses DataModFirenet;

end.
