//Atualizacoes:
//2026.12.11 - Criada: rotinas comuns da NFC-e no Phill, usadas pela rota firenet/nfces, pelo caixa e pelos emissores (ACBr agora, FlexDocs
//             depois): abrir a nota, os itens e os pagamentos, chave de acesso (CriarChaveAcesso do Funcoes1 do Firenet, calculada aqui,
//             sem COM), log (LogNfce do DataMod), resequenciar os itens (RecriarSequencialItensNfce) e a pasta dos XMLs.
unit NfceComum;

//##############################################################################
// A chave de acesso e calculada no Delphi (modulo 11), como no Firenet, para  //
// nao depender da NFe_Util (COM): o emissor da NFC-e pode ser o ACBr ou a     //
// FlexDocs. O numero da NFC-e e o NFC_CODIGO (GEN_NFCE no InsertSQL da UPNfce //
// devolvido pelo RETURNING), entao a chave da nota nova so e criada depois do //
// Post (GerarChaveNovaNfce), como o TBNfceAfterPost do Firenet.               //
// Os XMLs ficam em PASTA_EMPRESAS\<EMP_CODIGO>\nfces\<ano>\<mes>\ (PastaDFe), //
// no lugar do PAR_REPOSITORIONFCE, com os nomes do Firenet: <chave>-NFCe.xml, //
// <chave>-procNFCe.xml, <chave>-procCancNFCe.xml e <chave>-procInutNFCe.xml.  //
//##############################################################################

interface

uses System.SysUtils, DataModFirenet;

procedure AbrirNfce(DM: TDMFirenet; NFC_CODIGO: Integer);
procedure AbrirItensNfce(DM: TDMFirenet);
procedure AbrirPagamentosNfce(DM: TDMFirenet);
procedure CriarChaveNfce(DM: TDMFirenet);
procedure GerarChaveNovaNfce(DM: TDMFirenet);
procedure LogNfce(DM: TDMFirenet; NFC_CODIGO: Integer; const Nome, Descricao, Usuario: String);
procedure RecriarSequencialItensNfce(DM: TDMFirenet; NFC_CODIGO: Integer);
procedure ConferirNfceAberta(DM: TDMFirenet);
function PastaNfce(const Empresa: String; Emissao: TDate): String;
function ChaveAcessoDFe(UF: Integer; const AnoMes, CNPJ: String; Modelo, Serie, Numero, TipoEmissao: Integer; const CodigoNumerico: String): String;
function SoDigitos(const Texto: String): String;

implementation
uses FireDAC.Comp.Client, Funcoes, NfeComum;

function SoDigitos(const Texto: String): String;
//so os numeros do texto (LimparFormatacao do Firenet).
var i: Integer;
begin
  Result:='';
  for i:=1 to Length(Texto) do
    if CharInSet(Texto[i],['0'..'9']) then Result:=Result+Texto[i];
end;

function Zeros(const Texto: String; Tamanho: Integer): String;
//AlignText(Texto,'0',Tamanho,taRight) do Firenet (corta a esquerda se passar do tamanho).
begin
  Result:=Texto;
  if Length(Result)>Tamanho then Result:=Copy(Result,Length(Result)-Tamanho+1,Tamanho);
  while Length(Result)<Tamanho do Result:='0'+Result;
end;

function Modulo11(const Numero: String): String;
//Modulo11 do Funcoes1 do Firenet (pesos de 2 a 9 da direita para a esquerda; 10 e 11 viram 0).
var I, Soma, Multiplicador, Digito: Integer;
begin
  Soma:=0;
  Multiplicador:=2;
  for I:=Length(Numero) downto 1 do
  begin
    Soma:=Soma+(Ord(Numero[I])-Ord('0'))*Multiplicador;
    Inc(Multiplicador);
    if Multiplicador>9 then Multiplicador:=2;
  end;
  Digito:=11-(Soma mod 11);
  if Digito>=10 then Digito:=0;
  Result:=IntToStr(Digito);
end;

function ChaveAcessoDFe(UF: Integer; const AnoMes, CNPJ: String; Modelo, Serie, Numero, TipoEmissao: Integer; const CodigoNumerico: String): String;
//CriarChaveAcesso do Funcoes1 do Firenet: cUF (2) + AAMM (4) + CNPJ (14) + modelo (2) + serie (3) + numero (9) + tpEmis (1) + cNF (8) + DV.
var S: String;
begin
  S:=Zeros(IntToStr(UF),2)+Zeros(AnoMes,4)+Zeros(SoDigitos(CNPJ),14)+Zeros(IntToStr(Modelo),2)+Zeros(IntToStr(Serie),3)+
     Zeros(IntToStr(Numero),9)+IntToStr(TipoEmissao)+Zeros(SoDigitos(CodigoNumerico),8);
  Result:=S+Modulo11(S);
end;

function PastaNfce(const Empresa: String; Emissao: TDate): String;
//pasta dos XMLs das NFC-e da empresa (EMP_HASH) no mes da emissao. Nao cria a pasta.
begin
  Result:=PastaDFe(Empresa,'nfces',Emissao);
end;

procedure AbrirNfce(DM: TDMFirenet; NFC_CODIGO: Integer);
begin
  DM.TBNfce.Close;
  DM.TBNfce.ParamByName('codigo').AsInteger:=NFC_CODIGO;
  DM.TBNfce.Open;
  if DM.TBNfce.IsEmpty then
  raise Exception.Create('Nenhuma NFC-e selecionada.');
end;

procedure AbrirItensNfce(DM: TDMFirenet);
//a TBNfceItens nao tem MasterSource no DM do Phill: o NFC_CODIGO vai por parametro.
begin
  DM.TBNfceItens.Close;
  DM.TBNfceItens.ParamByName('NFC_CODIGO').AsInteger:=DM.TBNfceNFC_CODIGO.Value;
  DM.TBNfceItens.Open;
end;

procedure AbrirPagamentosNfce(DM: TDMFirenet);
//a TBNfcePagamentos tambem nao tem MasterSource: o NFC_CODIGO vai por parametro.
begin
  DM.TBNfcePagamentos.Close;
  DM.TBNfcePagamentos.ParamByName('NFC_CODIGO').AsInteger:=DM.TBNfceNFC_CODIGO.Value;
  DM.TBNfcePagamentos.Open;
end;

procedure CriarChaveNfce(DM: TDMFirenet);
//chave de acesso da NFC-e atual do DM.TBNfce (em Edit ou Insert), como o TBNfceAfterInsert/AfterPost do Firenet: UF e CNPJ do emitente,
//ano e mes da emissao, modelo, serie, numero (NFC_CODIGO), tipo de emissao e codigo numerico (gerado se estiver vazio).
var Emissao: String;
begin
  DM.AbrirEmpresaParametros;
  if Length(SoDigitos(DM.TBNfceNFC_CODIGONUMERICO.Value))<>8 then
  DM.TBNfceNFC_CODIGONUMERICO.Value:=GerarSenha(8,False,False);
  if SoDigitos(DM.TBEmpresaEMP_CNPJ.Value)='' then
  raise Exception.Create('A empresa não tem CNPJ: não foi possível criar a chave de acesso da NFC-e.');
  if DM.TBEmpresaEMP_ESTADOCODIGO.Value=0 then
  raise Exception.Create('A empresa não tem o código IBGE do estado: não foi possível criar a chave de acesso da NFC-e.');
  Emissao:=FormatDateTime('yymm',DM.TBNfceNFC_DTEMISSAO.Value);
  DM.TBNfceNFC_CHAVEACESSO.Value:=ChaveAcessoDFe(
    DM.TBEmpresaEMP_ESTADOCODIGO.Value,
    Emissao,
    DM.TBEmpresaEMP_CNPJ.Value,
    DM.TBNfceNFC_MODELO.Value,
    DM.TBNfceNFC_SERIE.Value,
    DM.TBNfceNFC_CODIGO.Value,
    StrToIntDef(Copy(DM.TBNfceNFC_TIPOEMISSAO.Value,1,1),1),
    DM.TBNfceNFC_CODIGONUMERICO.Value
  );
end;

procedure GerarChaveNovaNfce(DM: TDMFirenet);
//chave de acesso da NFC-e nova, logo depois do Post da inclusao (o NFC_CODIGO so existe depois do Post).
begin
  if DM.TBNfceNFC_CODIGO.IsNull or (DM.TBNfceNFC_CODIGO.Value=0) then
  raise Exception.Create('A NFC-e foi gravada sem número: não foi possível criar a chave de acesso.');
  DM.TBNfce.Edit;
  CriarChaveNfce(DM);
  DM.TBNfce.Post;
end;

procedure LogNfce(DM: TDMFirenet; NFC_CODIGO: Integer; const Nome, Descricao, Usuario: String);
//LogNfce + TBNfceLogsAfterInsert do DataMod do Firenet (NFCELOGS: o retorno da SEFAZ em cada envio, consulta, cancelamento...).
begin
  DM.TBNfceLogs.Close;
  DM.TBNfceLogs.ParamByName('codigo').AsInteger:=-1;
  DM.TBNfceLogs.Open;
  DM.TBNfceLogs.Insert;
  DM.TBNfceLogsNCL_NFCE.Value:=NFC_CODIGO;
  DM.TBNfceLogsNCL_NOME.Value:=Copy(Nome,1,DM.TBNfceLogsNCL_NOME.Size);
  DM.TBNfceLogsNCL_DESCRICAO.Value:=Descricao;
  DM.TBNfceLogsNCL_DATA.Value:=Date;
  DM.TBNfceLogsNCL_HORA.Value:=Time;
  DM.TBNfceLogsNCL_USUARIO.Value:=Copy(Usuario,1,DM.TBNfceLogsNCL_USUARIO.Size);
  DM.TBNfceLogs.Post;
  DM.TBNfceLogs.Close;
end;

procedure RecriarSequencialItensNfce(DM: TDMFirenet; NFC_CODIGO: Integer);
//RecriarSequencialItensNfce do DataMod do Firenet: renumera a sequencia dos itens (1, 2, 3...) e grava a ultima na capa.
var Q: TFDQuery;
begin
  Q:=TFDQuery.Create(nil);
  try
    Q.Connection:=DM.FDConnection1;
    Q.SQL.Text:=
      'merge into NFCEITENS NFCEITENS_DESTINO '+
      'using ( '+
      '  select '+
      '    RDB$DB_KEY as db_key, '+
      '    NCI_CODIGO, '+
      '    NCI_NOTA, '+
      '    row_number() over(partition by NCI_NOTA order by NCI_NOTA, NCI_CODIGO) as SEQ '+
      'from NFCEITENS where NCI_NOTA=:codigo order by NCI_NOTA, NCI_CODIGO) NFCEITENS_ORIGEM '+
      'on NFCEITENS_DESTINO.RDB$DB_KEY = NFCEITENS_ORIGEM.db_key '+
      'when matched then update set NFCEITENS_DESTINO.NCI_SEQUENCIA = NFCEITENS_ORIGEM.SEQ';
    Q.ParamByName('codigo').AsInteger:=NFC_CODIGO;
    Q.ExecSQL;

    Q.SQL.Text:='update NFCE set NFC_SEQUENCIAITEM=(select coalesce(max(NCI_SEQUENCIA),0) from NFCEITENS where NCI_NOTA=NFC_CODIGO) where NFC_CODIGO=:codigo';
    Q.ParamByName('codigo').AsInteger:=NFC_CODIGO;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure ConferirNfceAberta(DM: TDMFirenet);
//depois de autorizada (protocolo), finalizada, cancelada ou inutilizada, a NFC-e nao muda mais.
begin
  if DM.TBNfceNFC_STATUS.Value='F' then
  raise Exception.Create('Esta NFC-e já foi finalizada.');
  if DM.TBNfceNFC_STATUS.Value='C' then
  raise Exception.Create('Esta NFC-e está cancelada.');
  if DM.TBNfceNFC_STATUS.Value='I' then
  raise Exception.Create('Esta NFC-e está inutilizada.');
  if Trim(DM.TBNfceNFC_PROTOCOLO.Value)<>'' then
  raise Exception.Create('Esta NFC-e já foi autorizada para uso.');
  if DM.TBNfceNFC_STATUS.Value<>'A' then
  raise Exception.Create('Esta NFC-e não está em aberto.');
end;

end.
