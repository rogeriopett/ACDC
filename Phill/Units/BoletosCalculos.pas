//Atualizacoes:
//2026.12.01 - Criada: calculos dos boletos portados do DataMod2 do Firenet (CalcularTotaisBoleto e TBBoletosBeforePost) e as funcoes do Funcoes1 que eles usam.
//2026.12.01 - 085: nao recalcula nosso numero, barras e linha do boleto registrado pela API da Ailos (BOL_CODIGOSOLICITACAO).
unit BoletosCalculos;

//##############################################################################
// Calculos do boleto, iguais aos do Firenet. A rota /firenet/boletos chama:   //
//  - CalcularTotaisBoleto(DM): CalcularTotaisBoleto(False) do DataMod2.      //
//  - PrepararBoleto(DM, Apelido): o TBBoletosBeforePost do DataMod2 (datas,   //
//    auditoria, totais, nosso numero, codigo de barras e linha digitavel     //
//    de cada banco).                                                         //
// Os dois precisam da DM.TBBoletos em Insert/Edit. O BOL_CODIGO vem do       //
// GEN_BOLETOS no InsertSQL: na inclusao, a rota grava, reabre e grava de     //
// novo para o nosso numero sair com o codigo certo (no Firenet isso          //
// acontecia ao incluir os itens).                                            //
// Diferencas de proposito: AlignText->AT, ServerDate/ServerTime->Date/Time,  //
// Decimais2 e FatorVecto sem depender das configuracoes regionais.           //
//##############################################################################

interface

uses System.SysUtils, System.StrUtils, DataModFirenet;

procedure CalcularTotaisBoleto(DM: TDMFirenet);
procedure PrepararBoleto(DM: TDMFirenet; const Apelido: String);

function Decimais2(Value: Extended; Decs: Byte): String;
function DVGeral(Numero: String): String;
function DVNossoNumeroSicoob(Numero: String): String;
function FatorVecto(DTVecto: TDate): String;
function LimparFormatacao(Campo: String): String;
function Modulo10(Numero: String): String;
function Modulo11(Numero: String; Base: Byte = 9): String;

implementation
uses Funcoes;

procedure CalcularTotaisBoleto(DM: TDMFirenet);
//CalcularTotaisBoleto(False) do DataMod2 do Firenet (o QYAux de la e a Query1 daqui).
begin
  //atualiza o total do boleto.
  DM.Query1.Close;
  DM.Query1.SQL.Clear;
  DM.Query1.SQL.Add('select sum(REE_VALOR+REE_VALORACESSORIAS) as VALOR from BOLETOSITENS left join RECEBER on BOI_RECEBER=REE_CODIGO where BOI_BOLETO=:boleto');
  DM.Query1.ParamByName('boleto').AsInteger:=DM.TBBoletosBOL_CODIGO.Value;
  DM.Query1.Open;
  DM.TBBoletosBOL_VALORITENS.AsExtended:=DM.Query1.FieldByName('VALOR').AsExtended;
  DM.TBBoletosBOL_VALORTOTAL.AsExtended:=DM.TBBoletosBOL_VALORBOLETO.AsExtended+DM.TBBoletosBOL_VALORITENS.AsExtended+
                                         DM.TBBoletosBOL_VALORJUROS.AsExtended+DM.TBBoletosBOL_VALORMULTA.AsExtended;
  DM.Query1.Close;

  if DM.TBBoletosBOL_DESCPORC.AsExtended<0 then DM.TBBoletosBOL_DESCPORC.AsExtended:=0;
  if DM.TBBoletosBOL_DESCVALOR.AsExtended<0 then DM.TBBoletosBOL_DESCVALOR.AsExtended:=0;
  if DM.TBBoletosBOL_DESCPORC.AsExtended>0 then
  DM.TBBoletosBOL_DESCVALOR.AsExtended:=Decimais((DM.TBBoletosBOL_VALORTOTAL.AsExtended/100.00)*DM.TBBoletosBOL_DESCPORC.AsExtended,2) else

  if DM.TBBoletosBOL_VALORTOTAL.AsExtended>0 then
  DM.TBBoletosBOL_DESCPORC.AsExtended:=((DM.TBBoletosBOL_DESCVALOR.AsExtended*100.00)/DM.TBBoletosBOL_VALORTOTAL.AsExtended);
end;

procedure PrepararBoleto(DM: TDMFirenet; const Apelido: String);
//TBBoletosBeforePost do DataMod2 do Firenet, com a DM.TBBoletos em Insert/Edit (chamar logo antes do Post).
var NossoNumero, Barras, Livre, Campo1, Campo2, Campo3, Campo4, Campo5, S: String;
  A,M,D: Word;
begin
  DecodeDate(DM.TBBoletosBOL_DTCADASTRO.Value,A,M,D); //para gerar o nosso numero do sicredi.


  if DM.TBBoletosBOL_DTJUROSAPOS.IsNull then
  DM.TBBoletosBOL_DTJUROSAPOS.Value:=DM.TBBoletosBOL_DTVENCIMENTO.Value;

  if ((DM.TBBoletosBOL_DTDESCONTO.IsNull) or (DM.TBBoletosBOL_DTDESCONTO.Value>DM.TBBoletosBOL_DTVENCIMENTO.Value)) then
  DM.TBBoletosBOL_DTDESCONTO.Value:=DM.TBBoletosBOL_DTVENCIMENTO.Value;

  if DM.TBBoletosBOL_DIASBAIXA.Value>0 then
  DM.TBBoletosBOL_DTBAIXABANCO.Value:=DM.TBBoletosBOL_DTVENCIMENTO.Value+DM.TBBoletosBOL_DIASBAIXA.Value else
  DM.TBBoletosBOL_DTBAIXABANCO.Clear;

  if DM.TBBoletosBOL_DIASPROTESTO.Value>0 then
  DM.TBBoletosBOL_DTPROTESTO.Value:=DM.TBBoletosBOL_DTVENCIMENTO.Value+DM.TBBoletosBOL_DIASPROTESTO.Value else
  DM.TBBoletosBOL_DTPROTESTO.Clear;

  DM.TBBoletosBOL_DTATUALIZACAO.Value:=Date;
  DM.TBBoletosBOL_HRATUALIZACAO.Value:=Time;
  DM.TBBoletosBOL_USUARIO.Value:=Apelido;

  CalcularTotaisBoleto(DM);

  NossoNumero:=IntToStr(DM.TBBoletosBOL_CODIGO.Value);
  Barras:='';
  Livre:='';
  Campo1:='';
  Campo2:='';
  Campo3:='';
  Campo4:='';
  Campo5:='';

  {$REGION '001 - BANCO DO BRASIL'}
  if DM.TBBoletosCON_BANCO.Value=001 then //nosso numero = CCCCCCCSSSSSSSSSS
  begin
    if Length(DM.TBBoletosBOL_CONVENIO.Value)=7 then
    begin
      NossoNumero:=DM.TBBoletosBOL_CONVENIO.Value+AT(IntToStr(DM.TBBoletosBOL_CODIGO.Value),'0',10,taRight);
      Barras:=AT(IntToStr(DM.TBBoletosCON_BANCO.Value),'0',3,taRight);
      Barras:=Barras+'9';
      Barras:=Barras+FatorVecto(DM.TBBoletosBOL_DTVENCIMENTO.Value); //1111
      Barras:=Barras+AT(LimparFormatacao(Decimais2(DM.TBBoletosBOL_VALORTOTAL.AsExtended,2)),'0',10,taRight); //2222222222
      Barras:=Barras+'000000';
      Barras:=Barras+Copy(NossoNumero,1,17); //44444444444444444
      Barras:=Barras+Copy(DM.TBBoletosBOL_CARTEIRA.Value,1,2); //55
      Insert(DVGeral(Barras),Barras,5); //insere o DV na posicao 5.
    end else
    if Length(DM.TBBoletosBOL_CONVENIO.Value)=4 then
    begin
      NossoNumero:=DM.TBBoletosBOL_CONVENIO.Value+AT(IntToStr(DM.TBBoletosBOL_CODIGO.Value),'0',7,taRight);
      NossoNumero:=NossoNumero+Modulo11(NossoNumero,7); //base 7. ??
      Barras:=AT(IntToStr(DM.TBBoletosCON_BANCO.Value),'0',3,taRight);
      Barras:=Barras+'9';
      Barras:=Barras+FatorVecto(DM.TBBoletosBOL_DTVENCIMENTO.Value); //1111
      Barras:=Barras+AT(LimparFormatacao(Decimais2(DM.TBBoletosBOL_VALORTOTAL.AsExtended,2)),'0',10,taRight); //2222222222
      Barras:=Barras+Copy(NossoNumero,1,11); //44444444444
      Barras:=Barras+DM.TBBoletosCON_AGENCIA.Value; //5555
      Barras:=Barras+AT(DM.TBBoletosCON_CONTA.Value,'0',8,taRight); //66666666
      Barras:=Barras+Copy(DM.TBBoletosBOL_CARTEIRA.Value,1,2); //77
      Insert(DVGeral(Barras),Barras,5); //insere o DV na posicao 5.
    end else
    if Length(DM.TBBoletosBOL_CONVENIO.Value)=6 then
    begin
      NossoNumero:=DM.TBBoletosBOL_CONVENIO.Value+AT(IntToStr(DM.TBBoletosBOL_CODIGO.Value),'0',5,taRight);
      NossoNumero:=NossoNumero+Modulo11(NossoNumero,7); //base 7. ??
      Barras:=AT(IntToStr(DM.TBBoletosCON_BANCO.Value),'0',3,taRight);
      Barras:=Barras+'9';
      Barras:=Barras+FatorVecto(DM.TBBoletosBOL_DTVENCIMENTO.Value); //1111
      Barras:=Barras+AT(LimparFormatacao(Decimais2(DM.TBBoletosBOL_VALORTOTAL.AsExtended,2)),'0',10,taRight); //2222222222
      Barras:=Barras+Copy(NossoNumero,1,11); //44444444444
      Barras:=Barras+DM.TBBoletosCON_AGENCIA.Value; //5555
      Barras:=Barras+AT(DM.TBBoletosCON_CONTA.Value,'0',8,taRight); //66666666
      Barras:=Barras+Copy(DM.TBBoletosBOL_CARTEIRA.Value,1,2); //77
      Insert(DVGeral(Barras),Barras,5); //insere o DV na posicao 5.
    end;


    //341 9 X 1111 2222222222 333 444444444 5555 66666 7 888
    Campo1:=Copy(Barras,1,3);         //banco.
    Campo1:=Campo1+Copy(Barras,4,1);  //moeda.
    Campo1:=Campo1+Copy(Barras,20,5);
    Campo1:=Campo1+Modulo10(Campo1);
    Insert('.',Campo1,6);

    Campo2:=Copy(Barras,25,10);
    Campo2:=Campo2+Modulo10(Campo2);
    Insert('.',Campo2,6);

    Campo3:=Copy(Barras,35,10);
    Campo3:=Campo3+Modulo10(Campo3);
    Insert('.',Campo3,6);

    Campo4:=Copy(Barras,5,1);         //DVGeral.

    Campo5:=Copy(Barras,6,4);         //fator vecto;
    Campo5:=Campo5+Copy(Barras,10,10);//valor boleto.


    DM.TBBoletosBOL_NOSSONUMERO.Value:=NossoNumero;
    DM.TBBoletosBOL_CODIGOBARRAS.Value:=Barras;
    DM.TBBoletosBOL_LINHADIGITAVEL.Value:=Campo1+' '+Campo2+' '+Campo3+' '+Campo4+' '+Campo5;
  end;
  {$ENDREGION}

  {$REGION '033 - BANCO SANTANDER'}
  if DM.TBBoletosCON_BANCO.Value=033 then
  begin
    //1111111 2
    NossoNumero:=AT(IntToStr(DM.TBBoletosBOL_CODIGO.Value),'0',12,taRight);
    NossoNumero:=NossoNumero+Modulo11(NossoNumero);

    Barras:=AT(IntToStr(DM.TBBoletosCON_BANCO.Value),'0',3,taRight);
    Barras:=Barras+'9';
    Barras:=Barras+FatorVecto(DM.TBBoletosBOL_DTVENCIMENTO.Value); //1111
    Barras:=Barras+AT(LimparFormatacao(Decimais2(DM.TBBoletosBOL_VALORTOTAL.AsExtended,2)),'0',10,taRight); //2222222222
    //campo livre.
    Barras:=Barras+'9';
    Barras:=Barras+AT(DM.TBBoletosCON_CEDENTE.Value+IntToStr(DM.TBBoletosCON_CEDENTEDIGITO.Value),'0',7,taRight); //3333333
    Barras:=Barras+NossoNumero; //4444444444444
    Barras:=Barras+'0'; //IOF - Seguradoras (se 7% informar 7. Limitado a 9%)
    Barras:=Barras+AT(DM.TBBoletosBOL_CARTEIRA.Value,'0',3,taRight); //101=cobrança rápida com registro. 555.
    Insert(DVGeral(Barras),Barras,5); //insere o DV na posicao 5.

    //033 9 D 1111 2222222222 9 3333333 4444444444444 0 555
    //03399.xxxxD xxx41.915008 00008.000010 1 70090000018000
    Campo1:=Copy(Barras,1,3);         //banco.
    Campo1:=Campo1+Copy(Barras,4,1);  //moeda.
    Campo1:=Campo1+'9';               //fixo 9.
    Campo1:=Campo1+Copy(Barras,21,4); //código beneficiario padrao santander. tamanho 4.
    Campo1:=Campo1+Modulo10(Campo1);
    Insert('.',Campo1,6);

    Campo2:=Copy(Barras,25,3);        //restante do código do beneficiário.
    Campo2:=Campo2+Copy(NossoNumero,1,7);
    Campo2:=Campo2+Modulo10(Campo2);
    Insert('.',Campo2,6);

    Campo3:=Copy(NossoNumero,8,6);
    Campo3:=Campo3+'0';
    Campo3:=Campo3+Copy(Barras,42,3); //modalidade carteira. 101.
    Campo3:=Campo3+Modulo10(Campo3);
    Insert('.',Campo3,6);

    Campo4:=Copy(Barras,5,1);         //DVGeral.

    Campo5:=Copy(Barras,6,4);
    Campo5:=Campo5+Copy(Barras,10,10);

    DM.TBBoletosBOL_NOSSONUMERO.Value:=NossoNumero;
    DM.TBBoletosBOL_CODIGOBARRAS.Value:=Barras;
    DM.TBBoletosBOL_LINHADIGITAVEL.Value:=Campo1+' '+Campo2+' '+Campo3+' '+Campo4+' '+Campo5;
  end;
  {$ENDREGION}

  {$REGION '077 - BANCO INTER'}
  if DM.TBBoletosCON_BANCO.Value=077 then
  begin
    //07790.00116 12150.509391 05712.234557 1 13370000001000

    //linha digitável vem pelo retorno da API.
    //codigo de barras também.
//    //1111111 2
//    NossoNumero:=AT(IntToStr(DM.TBBoletosBOL_CODIGO.Value),'0',12,taRight);
//    NossoNumero:=NossoNumero+Modulo11(NossoNumero);
//
//    Barras:=AT(IntToStr(DM.TBBoletosCON_BANCO.Value),'0',3,taRight);
//    Barras:=Barras+'9';
//    Barras:=Barras+FatorVecto(DM.TBBoletosBOL_DTVENCIMENTO.Value); //1111
//    Barras:=Barras+AT(LimparFormatacao(Decimais2(DM.TBBoletosBOL_VALORTOTAL.AsExtended,2)),'0',10,taRight); //2222222222
//    //campo livre.
//    Barras:=Barras+'9';
//    Barras:=Barras+AT(DM.TBBoletosCON_CEDENTE.Value+IntToStr(DM.TBBoletosCON_CEDENTEDIGITO.Value),'0',7,taRight); //3333333
//    Barras:=Barras+NossoNumero; //4444444444444
//    Barras:=Barras+'0'; //IOF - Seguradoras (se 7% informar 7. Limitado a 9%)
//    Barras:=Barras+AT(DM.TBBoletosBOL_CARTEIRA.Value,'0',3,taRight); //101=cobrança rápida com registro. 555.
//    Insert(DVGeral(Barras),Barras,5); //insere o DV na posicao 5.
//
//    //033 9 D 1111 2222222222 9 3333333 4444444444444 0 555
//    //03399.xxxxD xxx41.915008 00008.000010 1 70090000018000
//    Campo1:=Copy(Barras,1,3);         //banco.
//    Campo1:=Campo1+Copy(Barras,4,1);  //moeda.
//    Campo1:=Campo1+'9';               //fixo 9.
//    Campo1:=Campo1+Copy(Barras,21,4); //código beneficiario padrao santander. tamanho 4.
//    Campo1:=Campo1+Modulo10(Campo1);
//    Insert('.',Campo1,6);
//
//    Campo2:=Copy(Barras,25,3);        //restante do código do beneficiário.
//    Campo2:=Campo2+Copy(NossoNumero,1,7);
//    Campo2:=Campo2+Modulo10(Campo2);
//    Insert('.',Campo2,6);
//
//    Campo3:=Copy(NossoNumero,8,6);
//    Campo3:=Campo3+'0';
//    Campo3:=Campo3+Copy(Barras,42,3); //modalidade carteira. 101.
//    Campo3:=Campo3+Modulo10(Campo3);
//    Insert('.',Campo3,6);
//
//    Campo4:=Copy(Barras,5,1);         //DVGeral.
//
//    Campo5:=Copy(Barras,6,4);
//    Campo5:=Campo5+Copy(Barras,10,10);

    //DM.TBBoletosBOL_NOSSONUMERO.Clear;
    //DM.TBBoletosBOL_CODIGOBARRAS.Clear;
    //DM.TBBoletosBOL_LINHADIGITAVEL.Clear;
  end;
  {$ENDREGION}

  {$REGION '104 - CAIXA SIGCB'}
  if (DM.TBBoletosCON_BANCO.Value=104) and (DM.TBBoletosCON_TIPOCOBRANCA.Value='SIGCB') then //caixa - 17 digitos. XYNNNNNNNNNNNNNNND.
  begin
    //gera campo nosso número.
    //X	Modalidade/Carteira de Cobrança (1-Registrada/2-Sem Registro)
    //Y	Emissão do boleto (4-Beneficiário)
    //NNNNNNNNNNNNNNN	Nosso Número (15 posições livres do Beneficiário)
    //D	*Dígito Verificador modulo 11 admite zero.
    NossoNumero:=IntToStr(DM.TBBoletosBOL_CARTEIRACOD.Value)+'4'+AT(IntToStr(DM.TBBoletosBOL_CODIGO.Value),'0',15,taRight);
    NossoNumero:=NossoNumero+Modulo11(NossoNumero);

    Livre:=Livre+AT(DM.TBBoletosCON_CEDENTE.Value,'0',6,taRight);
    Livre:=Livre+IntToStr(DM.TBBoletosCON_CEDENTEDIGITO.Value);
    Livre:=Livre+Copy(NossoNumero,3,3); //3a a 5a posicao do nosso numero.
    Livre:=Livre+Copy(NossoNumero,1,1); //modalidade carteira. 1a posicao nosso numero.
    Livre:=Livre+Copy(NossoNumero,6,3); //6a a 8a posicao do nosso numero.
    Livre:=Livre+Copy(NossoNumero,2,1); //identificador de emissao do boleto. 2a posicao do nosso numero.
    Livre:=Livre+Copy(NossoNumero,9,9); //9a a 17a posicao do nosso numero.

    Barras:=AT(IntToStr(DM.TBBoletosCON_BANCO.Value),'0',3,taRight);
    Barras:=Barras+'9';
    Barras:=Barras+FatorVecto(DM.TBBoletosBOL_DTVENCIMENTO.Value);
    Barras:=Barras+AT(LimparFormatacao(Decimais2(DM.TBBoletosBOL_VALORTOTAL.AsExtended,2)),'0',10,taRight);
    Barras:=Barras+AT(DM.TBBoletosCON_CEDENTE.Value,'0',6,taRight);
    Barras:=Barras+IntToStr(DM.TBBoletosCON_CEDENTEDIGITO.Value);
    Barras:=Barras+Copy(NossoNumero,3,3); //3a a 5a posicao do nosso numero.
    Barras:=Barras+Copy(NossoNumero,1,1); //modalidade carteira. 1a posicao nosso numero.
    Barras:=Barras+Copy(NossoNumero,6,3); //6a a 8a posicao do nosso numero.
    Barras:=Barras+Copy(NossoNumero,2,1); //identificador de emissao do boleto. 2a posicao do nosso numero.
    Barras:=Barras+Copy(NossoNumero,9,9); //9a a 17a posicao do nosso numero.
    Barras:=Barras+Modulo11(Livre);
    Insert(DVGeral(Barras),Barras,5);

    Campo1:=Copy(Barras,1,3);
    Campo1:=Campo1+Copy(Barras,4,1);
    Campo1:=Campo1+Copy(Barras,20,5);
    Campo1:=Campo1+Modulo10(Campo1);
    Insert('.',Campo1,6);

    Campo2:=Copy(Barras,25,10);
    Campo2:=Campo2+Modulo10(Campo2);
    Insert('.',Campo2,6);

    Campo3:=Copy(Barras,35,10);
    Campo3:=Campo3+Modulo10(Campo3);
    Insert('.',Campo3,6);

    Campo4:=Copy(Barras,5,1);

    Campo5:=Copy(Barras,6,4);
    Campo5:=Campo5+Copy(Barras,10,10);

    DM.TBBoletosBOL_NOSSONUMERO.Value:=NossoNumero;
    DM.TBBoletosBOL_CODIGOBARRAS.Value:=Barras;
    DM.TBBoletosBOL_LINHADIGITAVEL.Value:=Campo1+' '+Campo2+' '+Campo3+' '+Campo4+' '+Campo5;
  end;
  {$ENDREGION}

  {$REGION '237 - BRADESCO'}
  if DM.TBBoletosCON_BANCO.Value=237 then //BRADESCO - 11 dígitos + DV (modulo 11).
  begin
    //Obs.: Para o cálculo do dígito, será necessário acrescentar o número da carteira à esquerda antes do Nosso Número, e aplicar o módulo 11, com base 7.
    NossoNumero:=AT(IntToStr(DM.TBBoletosBOL_CODIGO.Value),'0',11,taRight);
    NossoNumero:=NossoNumero+Modulo11(AT(IntToStr(DM.TBBoletosBOL_CARTEIRACOD.Value),'0',2,taRight)+NossoNumero,7); //base 7.

    Barras:=AT(IntToStr(DM.TBBoletosCON_BANCO.Value),'0',3,taRight);
    Barras:=Barras+'9';
    Barras:=Barras+FatorVecto(DM.TBBoletosBOL_DTVENCIMENTO.Value); //1111
    Barras:=Barras+AT(LimparFormatacao(Decimais2(DM.TBBoletosBOL_VALORTOTAL.AsExtended,2)),'0',10,taRight); //2222222222
    //campo livre.
    Barras:=Barras+AT(DM.TBBoletosCON_AGENCIA.Value,'0',4,taRight); //3333
    Barras:=Barras+AT(IntToStr(DM.TBBoletosBOL_CARTEIRACOD.Value),'0',2,taRight); //44
    Barras:=Barras+AT(IntToStr(DM.TBBoletosBOL_CODIGO.Value),'0',11,taRight); //55555555555
    Barras:=Barras+AT(DM.TBBoletosCON_CONTA.Value,'0',7,taRight); //6666666
    Barras:=Barras+'0'; //7

    Insert(DVGeral(Barras),Barras,5); //insere o DV na posicao 5. (X).
    //2379X111122222222223333445555555555566666667
    Campo1:=Copy(Barras,1,3);         //banco.
    Campo1:=Campo1+Copy(Barras,4,1);  //moeda.
    Campo1:=Campo1+Copy(Barras,20,5); //5 primeiras posicoes do campo livre.
    Campo1:=Campo1+Modulo10(Campo1);
    Insert('.',Campo1,6);

    Campo2:=Copy(Barras,25,10);       //posicoes 6 a 15 do campo livre.
    Campo2:=Campo2+Modulo10(Campo2);
    Insert('.',Campo2,6);

    Campo3:=Copy(Barras,35,10);        //posicoes 16 a 25 do campo livre.
    Campo3:=Campo3+Modulo10(Campo3);
    Insert('.',Campo3,6);

    Campo4:=Copy(Barras,5,1);         //DVGeral.

    Campo5:=Copy(Barras,6,4);         //fator vecto;
    Campo5:=Campo5+Copy(Barras,10,10);//valor boleto.

    DM.TBBoletosBOL_NOSSONUMERO.Value:=NossoNumero;
    DM.TBBoletosBOL_CODIGOBARRAS.Value:=Barras;
    DM.TBBoletosBOL_LINHADIGITAVEL.Value:=Campo1+' '+Campo2+' '+Campo3+' '+Campo4+' '+Campo5;
  end;
  {$ENDREGION}

  {$REGION '085 - CECRED - VIACRED - AILOS'}
  //testado OK.
  //boleto registrado pela API da Ailos: nosso numero, barras e linha vieram da Ailos e nao podem ser recalculados.
  if (DM.TBBoletosCON_BANCO.Value=85) and (DM.TBBoletosBOL_CODIGOSOLICITACAO.Value='') then //CECRED - 17 dígitos. 8 primeiros digitos Conta Corrente + DV (sempre fixo) 9 dígitos número do boleto.
  begin
    NossoNumero:=AT(DM.TBBoletosCON_CONTA.Value+IntToStr(DM.TBBoletosCON_CONTADIGITO.Value),'0',8,taRight);
    NossoNumero:=NossoNumero+AT(IntToStr(DM.TBBoletosBOL_CODIGO.Value),'0',9,taRight);

    Barras:=AT(IntToStr(DM.TBBoletosCON_BANCO.Value),'0',3,taRight);
    Barras:=Barras+'9';
    Barras:=Barras+FatorVecto(DM.TBBoletosBOL_DTVENCIMENTO.Value); //9999
    Barras:=Barras+AT(LimparFormatacao(Decimais2(DM.TBBoletosBOL_VALORTOTAL.AsExtended,2)),'0',10,taRight); //9999999999
    Barras:=Barras+AT(DM.TBBoletosCON_CEDENTE.Value+IntToStr(DM.TBBoletosCON_CEDENTEDIGITO.Value),'0',6,taRight); //111111
    Barras:=Barras+AT(DM.TBBoletosCON_CONTA.Value+IntToStr(DM.TBBoletosCON_CONTADIGITO.Value),'0',8,taRight); //22222222
    Barras:=Barras+Copy(NossoNumero,Length(NossoNumero)-8,9); // AT(IntToStr(DM.TBBoletosBOL_CODIGO.Value),'0',9,taRight); //333333333
    Barras:=Barras+AT(IntToStr(DM.TBBoletosBOL_CARTEIRACOD.Value),'0',2,taRight); //44
    Insert(DVGeral(Barras),Barras,5); //insere o DV na posicao 5.
    //085 0 1 9999 9999999999 111111 22222222 333333333 44
    Campo1:=Copy(Barras,1,3);         //banco.
    Campo1:=Campo1+Copy(Barras,4,1);  //moeda.
    Campo1:=Campo1+Copy(Barras,20,5); //5 digitos do cedente. (convenio).
    Campo1:=Campo1+Modulo10(Campo1);
    Insert('.',Campo1,6);

    Campo2:=Copy(Barras,25,1);        //6o digito do cedente. (convenio).
    Campo2:=Campo2+Copy(Barras,26,8); //conta corrente.
    Campo2:=Campo2+Copy(Barras,34,1); //1o dígito codigo do boleto.
    Campo2:=Campo2+Modulo10(Campo2);
    Insert('.',Campo2,6);

    Campo3:=Copy(Barras,35,8);        //restante do codigo do boleto.
    Campo3:=Campo3+Copy(Barras,43,2); //codigo da carteira.
    Campo3:=Campo3+Modulo10(Campo3);
    Insert('.',Campo3,6);

    Campo4:=Copy(Barras,5,1);         //DVGeral.

    Campo5:=Copy(Barras,6,4);         //fator vecto;
    Campo5:=Campo5+Copy(Barras,10,10);//valor boleto.

    DM.TBBoletosBOL_NOSSONUMERO.Value:=NossoNumero;
    DM.TBBoletosBOL_CODIGOBARRAS.Value:=Barras;
    DM.TBBoletosBOL_LINHADIGITAVEL.Value:=Campo1+' '+Campo2+' '+Campo3+' '+Campo4+' '+Campo5;
  end;
  {$ENDREGION}

  {$REGION '341 - ITAU'}
  if DM.TBBoletosCON_BANCO.Value=341 then //nosso numero = CCC/NNNNNNNN-D - carteira + número + dígito.
  begin
    if (DM.TBBoletosBOL_CARTEIRACOD.Value<>126) and
       (DM.TBBoletosBOL_CARTEIRACOD.Value<>131) and
       (DM.TBBoletosBOL_CARTEIRACOD.Value<>146) and
       (DM.TBBoletosBOL_CARTEIRACOD.Value<>150) and
       (DM.TBBoletosBOL_CARTEIRACOD.Value<>168) then
    begin
      NossoNumero:=AT(IntToStr(DM.TBBoletosBOL_CODIGO.Value),'0',8,taRight);
      NossoNumero:=NossoNumero+Modulo10(DM.TBBoletosCON_AGENCIA.Value+DM.TBBoletosCON_CONTA.Value+
                                        AT(IntToStr(DM.TBBoletosBOL_CARTEIRACOD.Value),'0',3,taRight)+NossoNumero);
    end else
    begin
      NossoNumero:=AT(IntToStr(DM.TBBoletosBOL_CODIGO.Value),'0',8,taRight);
      NossoNumero:=NossoNumero+Modulo10(AT(IntToStr(DM.TBBoletosBOL_CARTEIRACOD.Value),'0',3,taRight)+NossoNumero);
    end;

    Barras:=AT(IntToStr(DM.TBBoletosCON_BANCO.Value),'0',3,taRight);
    Barras:=Barras+'9';
    Barras:=Barras+FatorVecto(DM.TBBoletosBOL_DTVENCIMENTO.Value); //1111
    Barras:=Barras+AT(LimparFormatacao(Decimais2(DM.TBBoletosBOL_VALORTOTAL.AsExtended,2)),'0',10,taRight); //2222222222
    Barras:=Barras+AT(IntToStr(DM.TBBoletosBOL_CARTEIRACOD.Value),'0',3,taRight); //333
    Barras:=Barras+NossoNumero; //já com digito verificador. //444444444
    Barras:=Barras+DM.TBBoletosCON_AGENCIA.Value; //5555
    Barras:=Barras+DM.TBBoletosCON_CONTA.Value; //66666
    Barras:=Barras+IntToStr(DM.TBBoletosCON_CONTADIGITO.Value); //7
    Barras:=Barras+'000'; //888
    Insert(DVGeral(Barras),Barras,5); //insere o DV na posicao 5.

    //341 9 X 1111 2222222222 333 444444444 5555 66666 7 888
    Campo1:=Copy(Barras,1,3);         //banco.
    Campo1:=Campo1+Copy(Barras,4,1);  //moeda.
    Campo1:=Campo1+Copy(Barras,20,3); //3 digitos da carteira.
    Campo1:=Campo1+Copy(Barras,23,2); //2 primeiros digitos do nosso numero.
    Campo1:=Campo1+Modulo10(Campo1);
    Insert('.',Campo1,6);

    Campo2:=Copy(Barras,25,6);        //restante do nosso numero.
    Campo2:=Campo2+Copy(Barras,31,1); //digito nosso numero.
    Campo2:=Campo2+Copy(Barras,32,3); //3 primeiros digitos da agencia.
    Campo2:=Campo2+Modulo10(Campo2);
    Insert('.',Campo2,6);

    Campo3:=Copy(Barras,35,1);        //restante da agencia.
    Campo3:=Campo3+Copy(Barras,36,6); //conta + digito
    Campo3:=Campo3+Copy(Barras,42,3); //3 zeros.
    Campo3:=Campo3+Modulo10(Campo3);
    Insert('.',Campo3,6);

    Campo4:=Copy(Barras,5,1);         //DVGeral.

    Campo5:=Copy(Barras,6,4);         //fator vecto;
    Campo5:=Campo5+Copy(Barras,10,10);//valor boleto.

    DM.TBBoletosBOL_NOSSONUMERO.Value:=NossoNumero;
    DM.TBBoletosBOL_CODIGOBARRAS.Value:=Barras;
    DM.TBBoletosBOL_LINHADIGITAVEL.Value:=Campo1+' '+Campo2+' '+Campo3+' '+Campo4+' '+Campo5;
  end;
  {$ENDREGION}

  {$REGION '748 - SICRED'}
  if DM.TBBoletosCON_BANCO.Value=748 then //AA/Bxxxxx-d Ano 2 digitos + '/' + byte (2 a 9) + codigo boleto com 5 digitos + dv.
  begin
    //DV = AAAA+PP+CCCCC+ (YY+B+XXXXX)  PP e CCCCC (posto e conta corrente) colocar no campo cedente.
    //O posto deve ser colocado no campo convenio.
    S:=ReverseString(IntToStr(DM.TBBoletosBOL_CODIGO.Value));
    S:=ReverseString(Copy(S,1,5)); //pega os últimos 5 dígitos.
    //NossoNumero:=Copy(IntToStr(A),3,2)+'2'+AT(IntToStr(DM.TBBoletosBOL_CODIGO.Value),'0',5,taRight);
    NossoNumero:=Copy(IntToStr(A),3,2)+'2'+AT(S,'0',5,taRight);
    NossoNumero:=NossoNumero+Modulo11(AT(DM.TBBoletosCON_AGENCIA.Value+DM.TBBoletosBOL_CONVENIO.Value+DM.TBBoletosCON_CEDENTE.Value,'0',11,taRight)+NossoNumero);

    Barras:=AT(IntToStr(DM.TBBoletosCON_BANCO.Value),'0',3,taRight);
    Barras:=Barras+'9';
    Barras:=Barras+FatorVecto(DM.TBBoletosBOL_DTVENCIMENTO.Value); //1111
    Barras:=Barras+AT(LimparFormatacao(Decimais2(DM.TBBoletosBOL_VALORTOTAL.AsExtended,2)),'0',10,taRight); //2222222222

    //campo livre.
    Livre:='1'; //1=cobranca. (tipo de cobrança). //3
    Livre:=Livre+AT(IntToStr(DM.TBBoletosBOL_CARTEIRACOD.Value),'0',1,taRight); //1=carteira simples. //4
    Livre:=Livre+AT(NossoNumero,'0',9,taRight); //555555555
    Livre:=Livre+AT(DM.TBBoletosCON_AGENCIA.Value,'0',4,taRight); //6666
    Livre:=Livre+AT(DM.TBBoletosBOL_CONVENIO.Value+DM.TBBoletosCON_CEDENTE.Value,'0',7,taRight); //posto+cedente //7777777
    Livre:=Livre+'1'; //8
    Livre:=Livre+'0'; //9
    Livre:=Livre+Modulo11(Livre);

    Barras:=Barras+Livre; //0
    Insert(DVGeral(Barras),Barras,5); //insere o DV na posicao 5.

    //748 9 1 1111 2222222222 3 4 555555555 6666 7777777 8 8 0
    Campo1:=Copy(Barras,1,3);         //banco.
    Campo1:=Campo1+Copy(Barras,4,1);  //moeda.
    //tá no campo livre... manual errado? Campo1:=Campo1+'1';               //1=com registro.
    Campo1:=Campo1+Copy(Livre,1,5);   //5 primeiras posicoes do campo livre.
    Campo1:=Campo1+Modulo10(Campo1);
    Insert('.',Campo1,6);

    Campo2:=Copy(Livre,6,10);         //6 a 15 posicoes do campo livre.
    Campo2:=Campo2+Modulo10(Campo2);
    Insert('.',Campo2,6);

    Campo3:=Copy(Livre,16,10);        //16 a 25 posicoes do campo livre.
    Campo3:=Campo3+Modulo10(Campo3);
    Insert('.',Campo3,6);

    Campo4:=Copy(Barras,5,1);         //DVGeral.

    Campo5:=Copy(Barras,6,4);         //fator vencimento.
    Campo5:=Campo5+Copy(Barras,10,10);//valor.

    DM.TBBoletosBOL_NOSSONUMERO.Value:=NossoNumero;
    DM.TBBoletosBOL_CODIGOBARRAS.Value:=Barras;
    DM.TBBoletosBOL_LINHADIGITAVEL.Value:=Campo1+' '+Campo2+' '+Campo3+' '+Campo4+' '+Campo5;
  end;
  {$ENDREGION}

  {$REGION '756 - SICOOB'}
  //testado OK.
  if DM.TBBoletosCON_BANCO.Value=756 then //SICOOB - 17 dígitos. 8 primeiros digitos Conta Corrente + DV (sempre fixo) 9 dígitos número do boleto.
  begin
    //1111 2222222222 3333333 4
    NossoNumero:=AT(DM.TBBoletosCON_AGENCIA.Value,'0',4,taRight);
    NossoNumero:=NossoNumero+AT(DM.TBBoletosCON_CEDENTE.Value+IntToStr(DM.TBBoletosCON_CEDENTEDIGITO.Value),'0',10,taRight);
    NossoNumero:=NossoNumero+AT(IntToStr(DM.TBBoletosBOL_CODIGO.Value),'0',7,taRight);
    NossoNumero:=NossoNumero+DVNossoNumeroSicoob(NossoNumero);

    Barras:=AT(IntToStr(DM.TBBoletosCON_BANCO.Value),'0',3,taRight);
    Barras:=Barras+'9';
    Barras:=Barras+FatorVecto(DM.TBBoletosBOL_DTVENCIMENTO.Value); //9999
    Barras:=Barras+AT(LimparFormatacao(Decimais2(DM.TBBoletosBOL_VALORTOTAL.AsExtended,2)),'0',10,taRight); //9999999999
    //campo livre.
    Barras:=Barras+AT(IntToStr(DM.TBBoletosBOL_CARTEIRACOD.Value),'0',1,taRight); //1
    Barras:=Barras+AT(DM.TBBoletosCON_AGENCIA.Value,'0',4,taRight); //2222
    Barras:=Barras+AT(IntToStr(DM.TBBoletosBOL_MODALIDADE.Value),'0',2,taRight); //'01'; //33 01=simples com registro. MODALIDADE.
    Barras:=Barras+AT(DM.TBBoletosCON_CEDENTE.Value+IntToStr(DM.TBBoletosCON_CEDENTEDIGITO.Value),'0',7,taRight); //4444444
    Barras:=Barras+Copy(NossoNumero,Length(NossoNumero)-7,8); //  AT(IntToStr(DM.TBBoletosBOL_CODIGO.Value),'0',8,taRight); //55555555
    Barras:=Barras+'001'; //666  001=parcela única.

    Insert(DVGeral(Barras),Barras,5); //insere o DV na posicao 5.
    //756 9 1 9999 9999999999 1 2222 33 4444444 55555555 666
    //75691.30359 01041.915008 00008.000010 1 70090000018000
    Campo1:=Copy(Barras,1,3);         //banco.
    Campo1:=Campo1+Copy(Barras,4,1);  //moeda.
    Campo1:=Campo1+Copy(Barras,20,1); //carteira.
    Campo1:=Campo1+Copy(Barras,21,4); //agencia.
    Campo1:=Campo1+Modulo10(Campo1);
    Insert('.',Campo1,6);

    Campo2:=Copy(Barras,25,2);        //modalidade. 01=simples com registro.
    Campo2:=Campo2+Copy(Barras,27,7); //codigo cedente.
    Campo2:=Campo2+Copy(NossoNumero,15,1); //Copy(Barras,34,1); //1o dígito codigo do boleto. (nosso num).
    Campo2:=Campo2+Modulo10(Campo2);
    Insert('.',Campo2,6);

    Campo3:=Copy(NossoNumero,16,7);   //Copy(Barras,35,7);        //restante do codigo do boleto.
    Campo3:=Campo3+Copy(Barras,42,3); //numero parcela. 001=unica.
    Campo3:=Campo3+Modulo10(Campo3);
    Insert('.',Campo3,6);

    Campo4:=Copy(Barras,5,1);         //DVGeral.

    Campo5:=Copy(Barras,6,4);
    Campo5:=Campo5+Copy(Barras,10,10);

    DM.TBBoletosBOL_NOSSONUMERO.Value:=NossoNumero;
    DM.TBBoletosBOL_CODIGOBARRAS.Value:=Barras;
    DM.TBBoletosBOL_LINHADIGITAVEL.Value:=Campo1+' '+Campo2+' '+Campo3+' '+Campo4+' '+Campo5;
  end;
  {$ENDREGION}
end;

//###### FUNCOES DO Funcoes1 DO FIRENET #######

function Decimais2(Value: Extended; Decs: Byte): String;
//como o Decimais2 do Firenet: arredonda e devolve com virgula e Decs casas, mas sem depender da configuracao regional
//do servidor (o FloatToStr de la daria ponto num Windows em ingles e o codigo de barras sairia errado).
var FS: TFormatSettings;
begin
  FS:=TFormatSettings.Create;
  FS.DecimalSeparator:=',';
  FS.ThousandSeparator:='.';
  if Decs>0 then
  Result:=FormatFloat('0.'+StringOfChar('0',Decs),Decimais(Value,Decs),FS) else
  Result:=FormatFloat('0',Decimais(Value,Decs),FS);
end;

function DVGeral(Numero: String):String;
var I, Soma, Multiplicador, Digito: Integer;
begin
  Soma:=0;
  Multiplicador:=2;
  for I:=Length(Numero) downto 1 do
  begin
    Soma:=Soma+(StrToInt(Numero[I])*Multiplicador);
    Inc(Multiplicador,1);
    if Multiplicador>9 then
    Multiplicador:=2;
  end;
  Digito:=11-(Soma mod 11);
  if (Digito=0) or (Digito>9) then
  Result:='1' else
  Result:=IntToStr(Digito);
end;

function DVNossoNumeroSicoob(Numero: String): String;
var I, Soma, Digito: Integer;
  Constante: String;
begin
  Soma:=0;
  Constante:='319731973197319731973';
  //Numero:=   '000100000000190000021'; //neste exemplo, retorna dv=8.
  for I:=Length(Numero) downto 1 do
  begin
    Soma:=Soma+(StrToInt(Numero[I])*StrToInt(Constante[I]));
  end;
  Digito:=(Soma mod 11); //MODULO 11.
  if ((Digito=0) or (Digito=1)) then
  Result:='0' else
  Result:=IntToStr(11-Digito);
end;

function FatorVecto(DTVecto: TDate):String;
//como o FatorVecto do Firenet, com a data base (07/10/1997) pelo EncodeDate em vez do StrToDate.
var Dias: Integer;
begin
  Dias:=Trunc(DTVecto)-Trunc(EncodeDate(1997,10,7));
  if Dias < 1000 then
  Result:='0' else
  if Dias > 9999 then
  Result:=IntToStr(Dias - 9000) else
  Result:=IntToStr(Dias);
end;

function LimparFormatacao(Campo: String): String;
begin
  Result:=StringReplace(StringReplace(StringReplace(StringReplace(StringReplace(StringReplace(StringReplace(Campo,
  '.','',[rfReplaceAll]),
  ',','',[rfReplaceAll]),
  '-','',[rfReplaceAll]),
  '/','',[rfReplaceAll]),
  ' ','',[rfReplaceAll]),
  '(','',[rfReplaceAll]),
  ')','',[rfReplaceAll]);
end;

function Modulo10(Numero: String): String;
var I, Soma, Multiplicador, Digito: Integer;
  S:String;
begin
  Soma:=0;
  Multiplicador:=2;
  for I:=Length(Numero) downto 1 do
  begin
    Digito:=StrToInt(Numero[I])*Multiplicador;
    if Digito>9 then //soma os dois digitos.
    begin
      S:=IntToStr(Digito);
      Digito:=(StrToInt(S[1])+StrToInt(S[2]));
    end;
    Soma:=Soma+Digito;
    if Multiplicador=2 then
    Multiplicador:=1 else
    Multiplicador:=2;
  end;
  Digito:=10-(Soma mod 10);
  if Digito>9 then
  Result:='0' else
  Result:=IntToStr(Digito);
end;

function Modulo11(Numero: String; Base: Byte = 9): String;
var I, Soma, Multiplicador, Digito: Integer;
begin
  Result:='';
  try
    Soma:=0;
    Multiplicador:=2;
    for I:=Length(Numero) downto 1 do
    begin
      Soma:=Soma+(StrToInt(Numero[I])*Multiplicador);
      Inc(Multiplicador);
      if Multiplicador > Base then
      Multiplicador:=2;
    end;
    Digito:=11-(Soma mod 11); //resto da divisao.
    if Digito>=10 then
    Digito:=0;
    Result:=Result+Chr(Digito+Ord('0'));
  except
    Result:='X'; //se X, então pode ser que tenha vindo caracteres no parametro numero.
  end;
end;

end.
