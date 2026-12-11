//Atualizacoes:
//2026.12.01 - Certificado digital A1 (.pfx) da empresa gravado na base de dados (tabela CERTIFICADOS, CER_CODIGO=1), como o Angus faz:
//             seleciona o arquivo, confere a senha, a validade e o CNPJ/CPF da empresa pelo ACBr e grava. Mostra o certificado gravado.
unit Certificados;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.Mask, Vcl.DBCtrls, Vcl.ExtCtrls, Vcl.Buttons,
  PngBitBtn, System.UITypes;

type
  TFormCertificados = class(TForm)
    Label1: TLabel;
    GroupBox1: TGroupBox;
    Label2: TLabel;
    Label3: TLabel;
    Label4: TLabel;
    Label5: TLabel;
    Label6: TLabel;
    Label7: TLabel;
    Label8: TLabel;
    Label9: TLabel;
    DBEdit1: TDBEdit;
    DBEdit2: TDBEdit;
    DBEdit3: TDBEdit;
    DBEdit4: TDBEdit;
    DBEdit5: TDBEdit;
    DBEdit6: TDBEdit;
    DBEdit7: TDBEdit;
    DBEdit8: TDBEdit;
    DBEdit9: TDBEdit;
    LabelSituacao: TLabel;
    GroupBox2: TGroupBox;
    Label10: TLabel;
    Label11: TLabel;
    Edit1: TEdit;
    Edit2: TEdit;
    PngBitBtn1: TPngBitBtn;
    Bevel1: TBevel;
    PngBitBtn2: TPngBitBtn;
    PngBitBtn3: TPngBitBtn;
    PngBitBtn4: TPngBitBtn;
    OpenDialog1: TOpenDialog;
    procedure FormShow(Sender: TObject);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure FormKeyPress(Sender: TObject; var Key: Char);
    procedure PngBitBtn1Click(Sender: TObject);
    procedure PngBitBtn2Click(Sender: TObject);
    procedure PngBitBtn3Click(Sender: TObject);
    procedure PngBitBtn4Click(Sender: TObject);
  private
    { Private declarations }
    procedure AbrirCertificado;
    procedure MostrarSituacao;
  public
    { Public declarations }
  end;

var
  FormCertificados: TFormCertificados;

const
  TamanhoMaximoCertificado=1024*1024; //um .pfx tem poucos KB; 1 MB e folga.

implementation
uses DataMod, Funcoes1, Main, DB, System.IOUtils, ACBrNFe, ACBrDFeSSL;
{$R *.dfm}

procedure TFormCertificados.FormShow(Sender: TObject);
begin
  AbrirCertificado;
end;

procedure TFormCertificados.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  DM.TBCertificados.Close; //nao deixa o arquivo do certificado carregado na memoria.
end;

procedure TFormCertificados.FormKeyPress(Sender: TObject; var Key: Char);
begin
  if Key=#27 then
  begin
    Key:=#0;
    Close;
  end;
end;

//registro unico: CER_CODIGO=1.
procedure TFormCertificados.AbrirCertificado;
begin
  DM.TBCertificados.Close;
  DM.TBCertificados.ParamByName('codigo').AsInteger:=1;
  DM.TBCertificados.Open;
  MostrarSituacao;
end;

procedure TFormCertificados.MostrarSituacao;
var Dias: Integer;
begin
  PngBitBtn3.Enabled:=not DM.TBCertificados.IsEmpty;

  if DM.TBCertificados.IsEmpty then
  begin
    LabelSituacao.Caption:='Nenhum certificado gravado na base de dados.';
    LabelSituacao.Font.Color:=clRed;
    Exit;
  end;

  Dias:=Trunc(DM.TBCertificadosCER_DTVALIDADE.Value)-Trunc(Date);
  if Dias<0 then
  begin
    LabelSituacao.Caption:='Certificado vencido há '+IntToStr(-Dias)+' dia(s).';
    LabelSituacao.Font.Color:=clRed;
  end else
  if Dias<=30 then
  begin
    LabelSituacao.Caption:='Certificado vence em '+IntToStr(Dias)+' dia(s).';
    LabelSituacao.Font.Color:=$000080FF; //laranja.
  end else
  begin
    LabelSituacao.Caption:='Certificado válido por mais '+IntToStr(Dias)+' dias.';
    LabelSituacao.Font.Color:=clGreen;
  end;
end;

//selecionar arquivo.
procedure TFormCertificados.PngBitBtn1Click(Sender: TObject);
begin
  if OpenDialog1.Execute then
  begin
    Edit1.Text:=OpenDialog1.FileName;
    Edit2.Clear;
    Edit2.SetFocus;
  end;
end;

//salvar: so grava se o certificado abrir com a senha, estiver no prazo e for da propria empresa
//(raiz do CNPJ, ou o CPF inteiro), como o enviar do /firenet/certificado do Phill.
procedure TFormCertificados.PngBitBtn2Click(Sender: TObject);
var
  NFe: TACBrNFe;
  Dados: TBytes;
  DadosPFX: AnsiString;
  Senha, DocEmpresa, DocCertificado: String;
  Validade: TDateTime;
begin
  if (Edit1.Text='') or (not FileExists(Edit1.Text)) then
  begin
    MessageDlg('Selecione o arquivo do certificado (.pfx).',mtWarning,[mbOk],0);
    PngBitBtn1.SetFocus;
    Exit;
  end;

  Senha:=Edit2.Text;
  if Senha='' then
  begin
    MessageDlg('Informe a senha do certificado.',mtWarning,[mbOk],0);
    Edit2.SetFocus;
    Exit;
  end;
  //o "|" separa as partes do NomeCertificado da NFe_Util (NomeCertificadoFlexDocs).
  if Pos('|',Senha)>0 then
  begin
    MessageDlg('A senha do certificado não pode ter o caractere "|", que a NFe_Util não aceita.',mtWarning,[mbOk],0);
    Edit2.SetFocus;
    Exit;
  end;

  Dados:=TFile.ReadAllBytes(Edit1.Text);
  if (Length(Dados)=0) or (Length(Dados)>TamanhoMaximoCertificado) then
  begin
    MessageDlg('O arquivo selecionado não é um certificado digital válido.',mtWarning,[mbOk],0);
    Exit;
  end;

  if (not DM.TBCertificados.IsEmpty) and
     (MessageDlg('Substituir o certificado gravado na base de dados?',mtConfirmation,[mbYes,mbNo],0)<>mrYes) then
  Exit;

  SetLength(DadosPFX,Length(Dados));
  Move(Dados[0],DadosPFX[1],Length(Dados));

  NFe:=TACBrNFe.Create(nil);
  Screen.Cursor:=crHourGlass;
  try
    //abre o certificado pela memoria, como sera usado depois (mesma configuracao do CarregarClassTrib).
    NFe.Configuracoes.Geral.SSLCryptLib      :=TSSLCryptLib(1); //cryOpenSSL;
    NFe.Configuracoes.Geral.SSLHttpLib       :=TSSLHttpLib(3); //httpOpenSSL;
    NFe.Configuracoes.Geral.SSLLib           :=TSSLLib(1); //libOpenSSL;
    NFe.Configuracoes.Geral.SSLXmlSignLib    :=TSSLXmlSignLib(4); //xsLibXml2;
    NFe.SSL.SSLtype                          :=NFe.Configuracoes.WebServices.SSLType;
    NFe.SSL.SSLCryptLib                      :=NFe.Configuracoes.Geral.SSLCryptLib;
    NFe.SSL.SSLHttpLib                       :=NFe.Configuracoes.Geral.SSLHttpLib;
    NFe.SSL.SSLXmlSignLib                    :=NFe.Configuracoes.Geral.SSLXmlSignLib;
    NFe.Configuracoes.Certificados.ArquivoPFX:='';
    NFe.Configuracoes.Certificados.DadosPFX  :=DadosPFX;
    NFe.Configuracoes.Certificados.Senha     :=AnsiString(Senha);
    try
      NFe.SSL.CarregarCertificado;
    except on ex:Exception do
      begin
        Screen.Cursor:=crDefault;
        MessageDlg('Não foi possível abrir o certificado. Confira o arquivo e a senha.'+#13#10#13#10+ex.Message,mtError,[mbOk],0);
        Exit;
      end;
    end;

    Validade:=NFe.SSL.CertDataVenc;
    if Validade<Now then
    begin
      Screen.Cursor:=crDefault;
      MessageDlg('Este certificado venceu em '+FormatDateTime('dd/mm/yyyy',Validade)+'.',mtError,[mbOk],0);
      Exit;
    end;

    //o certificado precisa ser da empresa: mesma raiz de CNPJ (matriz e filiais), ou o mesmo CPF.
    DocEmpresa:=SoNumeros(DM.TBEmpresaEMP_CNPJ.Value);
    DocCertificado:=SoNumeros(NFe.SSL.CertCNPJ);
    if DocCertificado='' then
    begin
      Screen.Cursor:=crDefault;
      MessageDlg('Não foi possível ler o CNPJ do certificado.',mtError,[mbOk],0);
      Exit;
    end;
    if ((Length(DocEmpresa)=14) and (Length(DocCertificado)=14) and (Copy(DocEmpresa,1,8)<>Copy(DocCertificado,1,8))) or
       (((Length(DocEmpresa)<>14) or (Length(DocCertificado)<>14)) and (DocEmpresa<>DocCertificado)) then
    begin
      Screen.Cursor:=crDefault;
      MessageDlg('Este certificado é do documento '+DocCertificado+', que não pertence a esta empresa ('+DocEmpresa+').',mtError,[mbOk],0);
      Exit;
    end;

    try
      if DM.TBCertificados.IsEmpty then
      begin
        DM.TBCertificados.Insert;
        DM.TBCertificadosCER_CODIGO.Value:=1;
      end else
      DM.TBCertificados.Edit;
      DM.TBCertificadosCER_ARQUIVO.LoadFromFile(Edit1.Text);
      DM.TBCertificadosCER_ARQUIVONOME.Value:=Copy(ExtractFileName(Edit1.Text),1,DM.TBCertificadosCER_ARQUIVONOME.Size);
      DM.TBCertificadosCER_SENHA.Value:=Senha; //texto puro (DN_PASSWORD), como no Angus.
      DM.TBCertificadosCER_TITULAR.Value:=Copy(NFe.SSL.CertRazaoSocial,1,DM.TBCertificadosCER_TITULAR.Size);
      DM.TBCertificadosCER_CNPJ.Value:=DocCertificado;
      DM.TBCertificadosCER_NUMEROSERIE.Value:=Copy(NFe.SSL.CertNumeroSerie,1,DM.TBCertificadosCER_NUMEROSERIE.Size);
      DM.TBCertificadosCER_CERTIFICADORA.Value:=Copy(NFe.SSL.CertCertificadora,1,DM.TBCertificadosCER_CERTIFICADORA.Size);
      DM.TBCertificadosCER_DTVALIDADE.Value:=Validade;
      DM.TBCertificadosCER_DTCADASTRO.Value:=DM.ServerDate;
      DM.TBCertificadosCER_HRCADASTRO.Value:=DM.ServerTime;
      DM.TBCertificadosCER_USUARIO.Value:=Copy(DM.UsuarioLogin,1,DM.TBCertificadosCER_USUARIO.Size);
      DM.TBCertificados.Post;
    except
      if DM.TBCertificados.State in dsEditModes then
      DM.TBCertificados.Cancel;
      raise;
    end;
  finally
    Screen.Cursor:=crDefault;
    NFe.Free;
  end;

  Edit1.Clear;
  Edit2.Clear;
  AbrirCertificado;
  MessageDlg('Certificado gravado na base de dados.',mtInformation,[mbOk],0);
end;

//remover.
procedure TFormCertificados.PngBitBtn3Click(Sender: TObject);
begin
  if DM.TBCertificados.IsEmpty then
  Exit;

  if MessageDlg('Remover o certificado gravado na base de dados?'+#13#10#13#10+
                'O Angus e as rotinas que usam o certificado da base ficarão sem certificado.',mtConfirmation,[mbYes,mbNo],0)<>mrYes then
  Exit;

  DM.TBCertificados.Delete;
  AbrirCertificado;
end;

//fechar.
procedure TFormCertificados.PngBitBtn4Click(Sender: TObject);
begin
  Close;
end;

end.
