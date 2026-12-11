//Atualizacoes:
//2026.12.08 - Criada: consulta do codigo de barras (GTIN) na SEFAZ pelo ACBrGTIN (FormProdutosGTIN do Firenet), op gtin de firenet/produtos.
//2026.12.08 - Schemas da consulta em <pasta do Phill.exe>\Schemas\GTIN (o ACBr procurava direto em Schemas\ e nao achava).
unit ProdutosGTIN;

//##############################################################################
// Consulta GTIN (FormProdutosGTIN do Firenet): o ACBrGTIN consulta o         //
// webservice da SEFAZ com o certificado A1 da empresa guardado na base       //
// (CarregarCertificadoEmpresa do Certificados), em producao. UF = a da tela  //
// (padrao: EMP_ESTADO). Devolve a descricao (maiusculas, sem acentos, como   //
// o Firenet), o NCM, o CEST e o retorno da SEFAZ. Os botoes Atualizar        //
// Descricao/NCM/CEST so preenchem o cadastro na tela do Angus, que o usuario //
// salva, como no Firenet (que so editava o registro, sem gravar).            //
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet;

function ConsultarGTIN(DM: TDMFirenet; Req: THorseRequest): TJSONObject;

implementation
uses ACBrGTIN, pcnConversao, ACBrUtil.Strings, Main, Funcoes, Certificados;

const
  PrefixLog='PRODUTOS.GTIN: ';

function SoDigitos(const Texto: String): String;
//codigo de barras tem ate 14 digitos: nao cabe no SoNumeros (Integer).
var C: Char;
begin
  Result:='';
  for C in Texto do
  if CharInSet(C,['0'..'9']) then Result:=Result+C;
end;

function ConsultarGTIN(DM: TDMFirenet; Req: THorseRequest): TJSONObject;
//op gtin: CODIGO (codigo de barras) e UF.
var
  GTIN: TACBrGTIN;
  Codigo, UF: String;
  Dados: TJSONObject;
begin
  GTIN:=nil;
  try
    try
      Codigo:=SoDigitos(Req.ContentFields.Field('CODIGO').AsString);
      if Codigo='' then
      raise Exception.Create('Código de barras não informado.');
      if not (Length(Codigo) in [8,12,13,14]) then
      raise Exception.Create('Código de barras inválido: o GTIN tem 8, 12, 13 ou 14 dígitos.');
      UF:=UpperCase(Trim(Req.ContentFields.Field('UF').AsString));
      if UF='' then
      begin
        DM.AbrirEmpresaParametros;
        UF:=UpperCase(Trim(DM.TBEmpresaEMP_ESTADO.Value));
      end;
      if Length(UF)<>2 then
      raise Exception.Create('Informe a UF do emitente.');
      FormMain.Logar(PrefixLog+'(gtin) '+Codigo+' '+UF);

      GTIN:=TACBrGTIN.Create(nil);
      CarregarCertificadoEmpresa(DM,GTIN);
      GTIN.Configuracoes.Geral.Salvar:=False;
      GTIN.Configuracoes.Geral.ExibirErroSchema:=False;
      //schemas na pasta GTIN, como na distribuicao do ACBr (consGTIN_v1.00.xsd e os que ele inclui).
      GTIN.Configuracoes.Arquivos.PathSchemas:=ExtractFilePath(ParamStr(0))+'Schemas'+PathDelim+'GTIN'+PathDelim;
      GTIN.Configuracoes.WebServices.UF:=UF;
      GTIN.Configuracoes.WebServices.Ambiente:=pcnConversao.taProducao;
      GTIN.Configuracoes.WebServices.Visualizar:=False;
      GTIN.Configuracoes.WebServices.Salvar:=False;
      GTIN.Consultar(Codigo);

      Dados:=TJSONObject.Create;
      Dados.AddPair('GTIN',Codigo);
      Dados.AddPair('UF',UF);
      Dados.AddPair('CSTAT',TJSONNumber.Create(GTIN.WebServices.Consulta.cStat));
      Dados.AddPair('XMOTIVO',GTIN.WebServices.Consulta.xMotivo);
      Dados.AddPair('TPGTIN',TJSONNumber.Create(GTIN.WebServices.Consulta.tpGTIN));
      if GTIN.WebServices.Consulta.dhResp>0 then
      Dados.AddPair('DHRESP',FormatDateTime('dd/mm/yyyy hh:nn:ss',GTIN.WebServices.Consulta.dhResp)) else
      Dados.AddPair('DHRESP','');
      Dados.AddPair('XPROD',UpperCase(TiraAcentos(GTIN.WebServices.Consulta.xProd)));
      Dados.AddPair('NCM',Trim(GTIN.WebServices.Consulta.NCM));
      Dados.AddPair('CEST',Trim(GTIN.WebServices.Consulta.CEST));
      Result:=TJSONObject.Create;
      Result.AddPair('erro','N');
      Result.AddPair('msg',Dados);
    except on ex:Exception do
      begin
        FormMain.Logar(PrefixLog+'(gtin) exception: '+ex.Message);
        Result:=TJSONObject.Create;
        Result.AddPair('erro','S');
        Result.AddPair('token','valido');
        Result.AddPair('msg','Consulta GTIN: '+ex.Message);
      end;
    end;
  finally
    FreeAndNil(GTIN);
  end;
end;

end.
