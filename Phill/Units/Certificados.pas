//Atualizacoes:
//2026.11.30 - Criado: certificado digital da empresa guardado na base dela (tabela CERTIFICADOS, versao 408 do Firenet).
//2026.12.08 - ConfigurarSSL e CarregarCertificadoEmpresa aceitam qualquer componente DFe do ACBr (TACBrDFe), para o ACBrGTIN.
unit Certificados;

//##############################################################################
// Certificado digital (A1, .pfx) da empresa, enviado pelo Angus.             //
// O arquivo fica em CERTIFICADOS.CER_ARQUIVO (registro unico, CER_CODIGO=1), //
// na base da propria empresa, com a senha em CER_SENHA (texto puro).         //
// O ACBr carrega o certificado direto da memoria (DadosPFX), sem arquivo.    //
// Uso: CarregarCertificadoEmpresa(DM, NFe) antes de usar o NFe.SSL.          //
//##############################################################################

interface

uses System.SysUtils, System.Classes, DataModFirenet, ACBrDFe, ACBrNFe;

procedure ConfigurarSSL(NFe: TACBrDFe);
procedure CarregarCertificadoEmpresa(DM: TDMFirenet; NFe: TACBrDFe);
function TabelaCertificadosExiste(DM: TDMFirenet): Boolean;

implementation
uses Data.DB, ACBrDFeSSL;

procedure ConfigurarSSL(NFe: TACBrDFe);
//mesma configuracao do CarregarClassTrib do Firenet (OpenSSL e libxml2).
begin
  NFe.Configuracoes.Geral.SSLCryptLib  :=TSSLCryptLib(1); //cryOpenSSL;
  NFe.Configuracoes.Geral.SSLHttpLib   :=TSSLHttpLib(3);  //httpOpenSSL;
  NFe.Configuracoes.Geral.SSLLib       :=TSSLLib(1);      //libOpenSSL;
  NFe.Configuracoes.Geral.SSLXmlSignLib:=TSSLXmlSignLib(4); //xsLibXml2;
  NFe.SSL.SSLtype                      :=NFe.Configuracoes.WebServices.SSLType;
  NFe.SSL.SSLCryptLib                  :=NFe.Configuracoes.Geral.SSLCryptLib;
  NFe.SSL.SSLHttpLib                   :=NFe.Configuracoes.Geral.SSLHttpLib;
  NFe.SSL.SSLXmlSignLib                :=NFe.Configuracoes.Geral.SSLXmlSignLib;
end;

function TabelaCertificadosExiste(DM: TDMFirenet): Boolean;
//a tabela vem na versao 408 da base do Firenet; base ainda nao atualizada nao tem.
begin
  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select count(*) as QTDE from RDB$RELATIONS where RDB$RELATION_NAME=''CERTIFICADOS''');
  DM.Query1.Open;
  Result:=DM.Query1.FieldByName('QTDE').AsInteger>0;
  DM.Query1.Close;
end;

procedure CarregarCertificadoEmpresa(DM: TDMFirenet; NFe: TACBrDFe);
//configura o SSL e carrega o certificado guardado na base da empresa da requisicao (DM ja conectado nela).
var
  Stream: TMemoryStream;
  Dados: AnsiString;
begin
  if not TabelaCertificadosExiste(DM) then
  raise Exception.Create('A base desta empresa ainda não tem a tabela de certificados. Atualize o Firenet (versão 408 da base).');

  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select CER_ARQUIVO, CER_SENHA from CERTIFICADOS where CER_CODIGO=1');
  DM.Query1.Open;
  if DM.Query1.IsEmpty or DM.Query1.FieldByName('CER_ARQUIVO').IsNull then
  raise Exception.Create('A empresa não tem certificado digital. Envie o certificado na tela Certificado Digital.');

  Stream:=TMemoryStream.Create;
  try
    TBlobField(DM.Query1.FieldByName('CER_ARQUIVO')).SaveToStream(Stream);
    SetLength(Dados,Stream.Size);
    if Stream.Size>0 then
    Move(Stream.Memory^,Dados[1],Stream.Size);
  finally
    Stream.Free;
  end;

  ConfigurarSSL(NFe);
  NFe.Configuracoes.Certificados.ArquivoPFX:='';
  NFe.Configuracoes.Certificados.DadosPFX:=Dados;
  NFe.Configuracoes.Certificados.Senha:=AnsiString(DM.Query1.FieldByName('CER_SENHA').AsString);
  DM.Query1.Close;
  NFe.SSL.CarregarCertificado;
end;

end.
