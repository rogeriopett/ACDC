//Atualizacoes:
//2026.12.11 - Criada: DANFCE em PDF pelo Angus (GerarDANFCE do NfceFast do Firenet, frxReport1), op danfce das rotas firenet/nfces e
//             firenet/caixa. O caixa imprime o PDF pelo navegador (papel de 80 mm, como o relatorio do Firenet).
unit NfceImpressao;

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet;

function PDFDanfce(DM: TDMFirenet; NFC_CODIGO: Integer; const Via: String): String;
function Danfce(DM: TDMFirenet; Req: THorseRequest): TJSONObject;

implementation
uses System.Classes, Data.DB, FireDAC.Comp.Client, frxClass, Main, Funcoes, NfceFast, NfceComum;

const
  PrefixLog='NFCE.IMPRESSAO: ';

function CriarFormNfceFast(DM: TDMFirenet): TFormNfceFast;
//o .dfm aponta para DMFirenet.FDConnection1: liga todas as queries e transacoes na conexao da requisicao (a empresa certa).
var i: Integer;
begin
  Result:=TFormNfceFast.Create(nil);
  for i:=0 to Result.ComponentCount-1 do
    if Result.Components[i] is TFDQuery then TFDQuery(Result.Components[i]).Connection:=DM.FDConnection1 else
    if Result.Components[i] is TFDTransaction then TFDTransaction(Result.Components[i]).Connection:=DM.FDConnection1;
end;

function PDFDanfce(DM: TDMFirenet; NFC_CODIGO: Integer; const Via: String): String;
//GerarDANFCE do NfceFast do Firenet. Devolve o PDF em base64.
var Form: TFormNfceFast;
begin
  Form:=CriarFormNfceFast(DM);
  try
    DM.AbrirEmpresaParametros;
    Form.QY01.Close;
    Form.QY01.ParamByName('codigo').AsInteger:=NFC_CODIGO;
    Form.QY01.Open;
    if Form.QY01.IsEmpty then
    raise Exception.Create('NFC-e não encontrada.');
    Form.QY01a.Open;
    if not Form.QY01b.Active then Form.QY01b.Open;

    Form.frxReport1.Variables['EMP_NOME']:=QuotedStr(DM.TBEmpresaEMP_NOME.Value);
    Form.frxReport1.Variables['EMP_CNPJ']:=QuotedStr(DM.TBEmpresaEMP_CNPJ.Value);
    Form.frxReport1.Variables['EMP_IE']:=QuotedStr(DM.TBEmpresaEMP_IE.Value);
    Form.frxReport1.Variables['EMP_ENDERECO1']:=QuotedStr(DM.TBEmpresaEMP_ENDERECO.Value+', '+DM.TBEmpresaEMP_NUMERO.Value+' - '+DM.TBEmpresaEMP_BAIRRO.Value);
    Form.frxReport1.Variables['EMP_ENDERECO2']:=QuotedStr(DM.TBEmpresaEMP_CIDADE.Value+' - '+DM.TBEmpresaEMP_ESTADO.Value+' - '+DM.TBEmpresaEMP_CEP.Value+' - Fone: '+DM.TBEmpresaEMP_FONE1.Value);
    Form.frxReport1.Variables['EMP_LOGO']:=QuotedStr('');
    Form.frxReport1.Variables['DESCONTOACRESCIMO']:=QuotedStr('');
    Form.frxReport1.Variables['CONSUMIDOR_DOC']:=QuotedStr('');
    Form.frxReport1.Variables['TRIBUTOS']:=QuotedStr(Format('%m',[Form.QY01.FieldByName('NFC_TOTALTRIBUTOS').AsExtended]));
    Form.frxReport1.Variables['VIA']:=QuotedStr(Via);
    Form.frxReport1.Variables['PROTOCOLO']:=QuotedStr(Form.QY01.FieldByName('NFC_PROTOCOLO').AsString);
    Form.frxReport1.Variables['PROTOCOLODH']:=QuotedStr(Form.QY01.FieldByName('NFC_PROTOCOLODH').AsString);
    Form.frxReport1.Variables['CONTINGENCIA']:=QuotedStr(Form.QY01.FieldByName('NFC_CONTINGENCIA').AsString);
    Form.frxReport1.Variables['AMBIENTE']:=QuotedStr(Trim(DM.TBParametrosPAR_TIPOAMBIENTENFCE.Value));
    Form.frxReport1.Variables['ENDERECO1']:=QuotedStr('');
    Form.frxReport1.Variables['ENDERECO2']:=QuotedStr('');
    if Form.QY01.FieldByName('CLI_NOME').AsString<>'CONSUMIDOR FINAL' then
    begin
      Form.frxReport1.Variables['ENDERECO1']:=QuotedStr(Form.QY01.FieldByName('NFC_ENDERECO').AsString+', '+Form.QY01.FieldByName('NFC_NUMERO').AsString+' '+Form.QY01.FieldByName('NFC_CEP').AsString);
      Form.frxReport1.Variables['ENDERECO2']:=QuotedStr(Form.QY01.FieldByName('NFC_BAIRRO').AsString+' - '+Form.QY01.FieldByName('NFC_CIDADE').AsString);
    end;
    CarregarLogoSVGFast(DM,Form.frxReport1);
    Result:=ExportarRelatorioBase64(Form.frxReport1,Form.frxPDFExport1);
  finally
    Form.Free;
  end;
end;

function Danfce(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op danfce: NFC_CODIGO e VIA (vazio = 'Via consumidor'). Devolve o PDF em base64 no msg.
var
  NFC_CODIGO: Integer;
  Via: String;
begin
  Result:=TJSONObject.Create;
  try
    NFC_CODIGO:=SoNumeros(Req.ContentFields.Field('NFC_CODIGO').AsString);
    Via:=Trim(Req.ContentFields.Field('VIA').AsString);
    if Via='' then Via:='Via consumidor';
    FormMain.Logar(PrefixLog+'(danfce) '+NFC_CODIGO.ToString);
    Result.AddPair('erro','N');
    Result.AddPair('msg',PDFDanfce(DM,NFC_CODIGO,Via));
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'(danfce) '+ex.Message);
      Result.Free;
      Result:=TJSONObject.Create;
      Result.AddPair('erro','S');
      Result.AddPair('token','valido');
      Result.AddPair('msg',ex.Message);
    end;
  end;
end;

end.
