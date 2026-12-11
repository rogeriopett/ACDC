//Atualizacoes:
//2026.12.07 - Criada: ZIP dos XMLs do mes dos documentos fiscais (FormZiparDFE do Firenet): NFe, NFCe, NFSe, CTe e MDFe, com as
//             mesmas mascaras de arquivo do Firenet. Substitui o ZipPeriodo do NfeImpressao (que so tinha as NFe).
unit ZiparDFE;

//##############################################################################
// A mesma tela do Firenet serve a NFe, a NFCe, a NFSe, o CTe e o MDFe: cada   //
// rota chama o ZipPeriodo na sua op (a da NFe e a zipperiodo de firenet/nfes)//
// e o Angus usa o componente ZiparDFE.jsx com o tipo da tela ja marcado.      //
// Pastas: PASTA_EMPRESAS\<EMP_CODIGO>\<nfes|nfces|nfses|ctes|mdfes>\<ano>\     //
// <mes com 2 digitos> (PastaDFe do NfeComum), no lugar dos PAR_REPOSITORIOxxx.//
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse;

function ZipPeriodo(Req: THorseRequest; const Empresa: String): TJSONObject;

implementation
uses System.Classes, System.IOUtils, System.Types, System.Zip, Main, Funcoes, NfeComum;

const
  PrefixLog='ZIPARDFE: ';

type
  TTipoDFe=record
    Campo: String;          //campo S/N da requisicao
    Nome: String;           //nome nas mensagens
    Pasta: String;          //subpasta da empresa
    Mascaras: TArray<String>;
  end;

function TiposDFe: TArray<TTipoDFe>;
//as mascaras sao as do BitBtn1Click do FormZiparDFE do Firenet.
  function Tipo(const Campo, Nome, Pasta: String; const Mascaras: TArray<String>): TTipoDFe;
  begin
    Result.Campo:=Campo;
    Result.Nome:=Nome;
    Result.Pasta:=Pasta;
    Result.Mascaras:=Mascaras;
  end;
begin
  Result:=[Tipo('NFE' ,'NFe' ,'nfes' ,['*procNFe.*','*procCCe.*','*procCancNFe.*','*procInutNFe.*']),
           Tipo('NFCE','NFCe','nfces',['*procNFCe.*','*procCCe.*','*procCancNFCe.*','*procInutNFCe.*']),
           Tipo('NFSE','NFSe','nfses',['*rps-lot.*','*NFSe.*']),
           Tipo('CTE' ,'CTe' ,'ctes' ,['*procCTe.*','*procCancCTe.*','*procInutCTe.*']),
           Tipo('MDFE','MDFe','mdfes',['*procMDFe.*','*procCancMDFe.*','*procEncMDFe.*'])];
end;

function RetornoOK(Msg: TJSONValue): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','N');
  Result.AddPair('msg',Msg);
end;

function RetornoErro(const Msg: String): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','S');
  Result.AddPair('token','valido');
  Result.AddPair('msg',Msg);
end;

function ApelidoUsuario(Req: THorseRequest): String;
//o GetUserFromToken cria um objeto novo a cada chamada.
var Usuario: TJSONObject;
begin
  Result:='';
  Usuario:=GetUserFromToken(Req);
  try
    if Assigned(Usuario) then Result:=Usuario.GetValue<String>('USU_APELIDO','');
  finally
    Usuario.Free;
  end;
end;

function ZipPeriodo(Req: THorseRequest; const Empresa: String): TJSONObject;
//ANO, MES e NFE, NFCE, NFSE, CTE, MDFE (S/N, pelo menos um). Devolve {NOME (DFe-aaaa-mm.zip), ARQUIVO (base64), QUANTIDADE,
//TIPOS: [{TIPO, QUANTIDADE}]}. Diferenca do Firenet: tipo marcado sem a pasta do mes nao interrompe (volta com QUANTIDADE 0);
//o erro so vem quando nenhum dos tipos marcados tem arquivos.
var
  Retorno, Item: TJSONObject;
  ListaTipos: TJSONArray;
  Ano, Mes, Qtde, Marcados: Integer;
  Pasta, Mascara, Arq, Periodo: String;
  Tipo: TTipoDFe;
  Arquivos: TStringList;
  Stream: TMemoryStream;
  Zip: TZipFile;
begin
  ListaTipos:=nil;
  Arquivos:=TStringList.Create;
  try
    try
      Ano:=SoNumeros(Req.ContentFields.Field('ANO').AsString);
      Mes:=SoNumeros(Req.ContentFields.Field('MES').AsString);
      if (Ano<2000) or (Ano>2100) or (Mes<1) or (Mes>12) then
      raise Exception.Create('Informe o mês e o ano.');
      Periodo:=Format('%.2d/%d',[Mes,Ano]);

      Arquivos.Sorted:=True;
      Arquivos.Duplicates:=dupIgnore;
      ListaTipos:=TJSONArray.Create;
      Marcados:=0;
      for Tipo in TiposDFe do
      begin
        if UpperCase(Trim(Req.ContentFields.Field(Tipo.Campo).AsString))<>'S' then Continue;
        Inc(Marcados);
        Qtde:=Arquivos.Count;
        Pasta:=PastaDFe(Empresa,Tipo.Pasta,EncodeDate(Ano,Mes,1));
        if TDirectory.Exists(Pasta) then
        for Mascara in Tipo.Mascaras do
          for Arq in TDirectory.GetFiles(Pasta,Mascara) do Arquivos.Add(Arq);
        Item:=TJSONObject.Create;
        Item.AddPair('TIPO',Tipo.Nome);
        Item.AddPair('QUANTIDADE',TJSONNumber.Create(Arquivos.Count-Qtde));
        ListaTipos.AddElement(Item);
      end;
      if Marcados=0 then
      raise Exception.Create('Selecione pelo menos um tipo de arquivo a ser incluído.');
      if Arquivos.Count=0 then
      raise Exception.Create('Não há arquivos dos documentos selecionados de '+Periodo+' no servidor.');

      Stream:=TMemoryStream.Create;
      try
        Zip:=TZipFile.Create;
        try
          Zip.Open(Stream,zmWrite);
          for Arq in Arquivos do
          Zip.Add(Arq,ExtractFileName(Arq));
          Zip.Close;
        finally
          Zip.Free;
        end;
        Retorno:=TJSONObject.Create;
        Retorno.AddPair('NOME',Format('DFe-%d-%.2d.zip',[Ano,Mes]));
        Retorno.AddPair('ARQUIVO',StreamToBase64(Stream));
      finally
        Stream.Free;
      end;
      Retorno.AddPair('QUANTIDADE',TJSONNumber.Create(Arquivos.Count));
      Retorno.AddPair('TIPOS',ListaTipos);
      ListaTipos:=nil;
      FormMain.Logar(PrefixLog+Periodo+': '+Arquivos.Count.ToString+' arquivos por '+ApelidoUsuario(Req));
      Result:=RetornoOK(Retorno);
    except on ex:Exception do
      begin
        FreeAndNil(ListaTipos);
        FormMain.Logar(PrefixLog+'exception: '+ex.Message);
        Result:=RetornoErro(ex.Message);
      end;
    end;
  finally
    Arquivos.Free;
  end;
end;

end.
