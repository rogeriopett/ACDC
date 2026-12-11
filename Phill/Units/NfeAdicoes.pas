//Atualizacoes:
//2026.12.09 - Criada: adicoes da declaracao de importacao do item da NF-e (FormNfeItensAdicoes do Firenet), ops de firenet/nfes.
unit NfeAdicoes;

//##############################################################################
// Adicoes da DI do item da NF-e (tabela NFEITENSADICOES), port do            //
// FormNfeItensAdicoes do Firenet (no Firenet, menu do botao direito na grade //
// dos itens). Grava pela TBNfeItensAdicoes (sem eventos e sem MasterSource:  //
// o item vai pelo parametro NFI_CODIGO; o AfterInsert do Firenet esta aqui). //
// Conferencias do leiaute (o Firenet nao conferia): numero da adicao e       //
// sequencia de 1 a 999, codigo do fabricante obrigatorio (ate 60), desconto  //
// nao negativo, drawback so com numeros (ate 11) e numero + sequencia sem    //
// repetir no item. So altera a NF-e em aberto e sem protocolo.               //
// Ops: adicoes (livre; lista do item), adicaoinserir, adicaoatualizar e      //
// adicaoexcluir (registradas; devolvem a lista). ContarAdicoes poe o ADICOES //
// (quantidade) nos itens do visualizar da NF-e.                              //
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet;

function Adicoes(DM: TDMFirenet; Req: THorseRequest; const Operacao: String): TJSONObject;
procedure ContarAdicoes(DM: TDMFirenet; Nfe: Integer; Itens: TJSONArray);

implementation
uses DataSet.Serialize, Main, Funcoes, Firenet.Nfes;

const
  PrefixLog='FIRENET.NFE.ADICOES: ';
  MaxAdicoes=999;

type
  TAdicao = record
    Numero, Sequencia: Integer;
    Fabricante, Drawback: String;
    Desconto: Extended;
  end;

function RetornoErro(const Msg: String): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','S');
  Result.AddPair('token','valido');
  Result.AddPair('msg',Msg);
end;

function Digitos(const Texto: String): String;
var C: Char;
begin
  Result:='';
  for C in Texto do
  if CharInSet(C,['0'..'9']) then Result:=Result+C;
end;

function Campo(Req: THorseRequest; const Nome: String): String;
begin
  Result:=Trim(Req.ContentFields.Field(Nome).AsString);
end;

procedure ContarAdicoes(DM: TDMFirenet; Nfe: Integer; Itens: TJSONArray);
//ADICOES = quantidade de adicoes de cada item (a grade dos itens mostra a DI e avisa quando falta adicao).
var
  I, Item, Qtde: Integer;
  Obj: TJSONObject;
begin
  DM.Query1.Close;
  DM.Query1.SQL.Text:='select A.NFA_NFEITEM, count(*) as QTDE from NFEITENSADICOES A '+
                      'join NFEITENS I on I.NFI_CODIGO=A.NFA_NFEITEM where I.NFI_NOTA=:nfe group by A.NFA_NFEITEM';
  DM.Query1.ParamByName('nfe').AsInteger:=Nfe;
  DM.Query1.Open;
  for I:=0 to Itens.Count-1 do
  if Itens.Items[I] is TJSONObject then
  begin
    Obj:=TJSONObject(Itens.Items[I]);
    Item:=Obj.GetValue<Integer>('NFI_CODIGO',0);
    if DM.Query1.Locate('NFA_NFEITEM',Item,[]) then Qtde:=DM.Query1.FieldByName('QTDE').AsInteger else Qtde:=0;
    Obj.AddPair('ADICOES',TJSONNumber.Create(Qtde));
  end;
  DM.Query1.Close;
end;

procedure AbrirAdicoes(DM: TDMFirenet; Item: Integer);
begin
  DM.TBNfeItensAdicoes.Close;
  DM.TBNfeItensAdicoes.ParamByName('NFI_CODIGO').AsInteger:=Item;
  DM.TBNfeItensAdicoes.Open;
end;

function Lista(DM: TDMFirenet; Item: Integer): TJSONObject;
begin
  AbrirAdicoes(DM,Item);
  Result:=TJSONObject.Create;
  Result.AddPair('erro','N');
  Result.AddPair('msg',DM.TBNfeItensAdicoes.ToJSONArray);
  DM.TBNfeItensAdicoes.Close;
end;

procedure ConferirItem(DM: TDMFirenet; Nfe, Item: Integer);
//a NF-e existe e o item e dela.
begin
  if Nfe=0 then raise Exception.Create('NF-e não informada.');
  if Item=0 then raise Exception.Create('Salve o item antes de informar as adições.');
  DM.TBNfe.Close;
  DM.TBNfe.ParamByName('codigo').AsInteger:=Nfe;
  DM.TBNfe.Open;
  if DM.TBNfe.IsEmpty then raise Exception.Create('NF-e não encontrada.');

  DM.Query1.Close;
  DM.Query1.SQL.Text:='select NFI_CODIGO from NFEITENS where NFI_CODIGO=:item and NFI_NOTA=:nfe';
  DM.Query1.ParamByName('item').AsInteger:=Item;
  DM.Query1.ParamByName('nfe').AsInteger:=Nfe;
  DM.Query1.Open;
  if DM.Query1.IsEmpty then raise Exception.Create('Item não encontrado nesta NF-e.');
  DM.Query1.Close;
end;

function LerAdicao(Req: THorseRequest): TAdicao;
begin
  Result.Numero:=StrToIntDef(Digitos(Copy(Campo(Req,'NFA_NUMERO'),1,9)),0);
  Result.Sequencia:=StrToIntDef(Digitos(Copy(Campo(Req,'NFA_SEQUENCIA'),1,9)),0);
  Result.Fabricante:=San(Campo(Req,'NFA_FABRICANTE'),0);
  Result.Drawback:=Digitos(Campo(Req,'NFA_DRAWBACK'));
  if Campo(Req,'NFA_DESCONTODI')='' then
  Result.Desconto:=0 else
  Result.Desconto:=Req.ContentFields.Field('NFA_DESCONTODI').AsExtended;

  if (Result.Numero<1) or (Result.Numero>999) then
  raise Exception.Create('Informe o número da adição (1 a 999).');
  if (Result.Sequencia<1) or (Result.Sequencia>999) then
  raise Exception.Create('Informe a sequência do item na adição (1 a 999).');
  if Result.Fabricante='' then
  raise Exception.Create('Informe o código do fabricante estrangeiro.');
  if Length(Result.Fabricante)>60 then
  raise Exception.Create('O código do fabricante pode ter até 60 caracteres.');
  if Result.Desconto<0 then
  raise Exception.Create('O desconto não pode ser negativo.');
  if Length(Result.Drawback)>11 then
  raise Exception.Create('O número do ato concessório de drawback tem até 11 números.');
end;

procedure ConferirRepetida(DM: TDMFirenet; Item, Codigo: Integer; const A: TAdicao);
begin
  DM.Query1.Close;
  DM.Query1.SQL.Text:='select first 1 NFA_CODIGO from NFEITENSADICOES '+
                      'where NFA_NFEITEM=:item and NFA_NUMERO=:numero and NFA_SEQUENCIA=:sequencia and NFA_CODIGO<>:codigo';
  DM.Query1.ParamByName('item').AsInteger:=Item;
  DM.Query1.ParamByName('numero').AsInteger:=A.Numero;
  DM.Query1.ParamByName('sequencia').AsInteger:=A.Sequencia;
  DM.Query1.ParamByName('codigo').AsInteger:=Codigo;
  DM.Query1.Open;
  if not DM.Query1.IsEmpty then
  raise Exception.Create('Já existe a adição '+A.Numero.ToString+', sequência '+A.Sequencia.ToString+', neste item.');
  DM.Query1.Close;
end;

procedure Gravar(DM: TDMFirenet; const A: TAdicao);
begin
  DM.TBNfeItensAdicoesNFA_NUMERO.Value:=A.Numero;
  DM.TBNfeItensAdicoesNFA_SEQUENCIA.Value:=A.Sequencia;
  DM.TBNfeItensAdicoesNFA_FABRICANTE.Value:=A.Fabricante;
  DM.TBNfeItensAdicoesNFA_DESCONTODI.AsExtended:=A.Desconto;
  if A.Drawback='' then DM.TBNfeItensAdicoesNFA_DRAWBACK.Clear else DM.TBNfeItensAdicoesNFA_DRAWBACK.Value:=A.Drawback;
end;

procedure Inserir(DM: TDMFirenet; Req: THorseRequest; Item: Integer);
var A: TAdicao;
begin
  A:=LerAdicao(Req);
  ConferirRepetida(DM,Item,0,A);
  AbrirAdicoes(DM,Item);
  if DM.TBNfeItensAdicoes.RecordCount>=MaxAdicoes then
  raise Exception.Create('O item aceita até '+MaxAdicoes.ToString+' adições.');

  FormMain.Logar(PrefixLog+'(inserir) item '+Item.ToString+', adição '+A.Numero.ToString+'/'+A.Sequencia.ToString);
  DM.TBNfeItensAdicoes.Insert;
  try
    //AfterInsert da TBNfeItensAdicoes do Firenet.
    DM.TBNfeItensAdicoesNFA_NFEITEM.Value:=Item;
    DM.TBNfeItensAdicoesNFA_DESCONTODI.Value:=0;
    Gravar(DM,A);
    DM.TBNfeItensAdicoes.Post;
  except
    DM.TBNfeItensAdicoes.Cancel;
    raise;
  end;
end;

procedure Atualizar(DM: TDMFirenet; Req: THorseRequest; Item: Integer);
var
  A: TAdicao;
  NFA_CODIGO: Integer;
begin
  NFA_CODIGO:=SoNumeros(Campo(Req,'NFA_CODIGO'));
  A:=LerAdicao(Req);
  ConferirRepetida(DM,Item,NFA_CODIGO,A);
  AbrirAdicoes(DM,Item);
  if not DM.TBNfeItensAdicoes.Locate('NFA_CODIGO',NFA_CODIGO,[]) then
  raise Exception.Create('Adição não encontrada neste item.');

  FormMain.Logar(PrefixLog+'(atualizar) '+NFA_CODIGO.ToString+', item '+Item.ToString);
  DM.TBNfeItensAdicoes.Edit;
  try
    Gravar(DM,A);
    DM.TBNfeItensAdicoes.Post;
  except
    DM.TBNfeItensAdicoes.Cancel;
    raise;
  end;
end;

procedure Excluir(DM: TDMFirenet; Req: THorseRequest; Item: Integer);
var NFA_CODIGO: Integer;
begin
  NFA_CODIGO:=SoNumeros(Campo(Req,'NFA_CODIGO'));
  AbrirAdicoes(DM,Item);
  if not DM.TBNfeItensAdicoes.Locate('NFA_CODIGO',NFA_CODIGO,[]) then
  raise Exception.Create('Adição não encontrada neste item.');
  FormMain.Logar(PrefixLog+'(excluir) '+NFA_CODIGO.ToString+', item '+Item.ToString);
  DM.TBNfeItensAdicoes.Delete;
end;

function Adicoes(DM: TDMFirenet; Req: THorseRequest; const Operacao: String): TJSONObject;
//NFE_CODIGO e NFI_CODIGO em todas as ops; NFA_CODIGO no atualizar e no excluir.
var NFE_CODIGO, NFI_CODIGO: Integer;
begin
  try
    NFE_CODIGO:=SoNumeros(Campo(Req,'NFE_CODIGO'));
    NFI_CODIGO:=SoNumeros(Campo(Req,'NFI_CODIGO'));
    ConferirItem(DM,NFE_CODIGO,NFI_CODIGO);
    if Operacao<>'adicoes' then
    ConferirNfeAberta(DM); //Firenet.Nfes

    if Operacao='adicaoinserir'   then Inserir(DM,Req,NFI_CODIGO) else
    if Operacao='adicaoatualizar' then Atualizar(DM,Req,NFI_CODIGO) else
    if Operacao='adicaoexcluir'   then Excluir(DM,Req,NFI_CODIGO) else
    if Operacao<>'adicoes' then
    raise Exception.Create('Recurso não encontrado.');

    Result:=Lista(DM,NFI_CODIGO);
    DM.TBNfe.Close;
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'('+Operacao+') exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

end.
