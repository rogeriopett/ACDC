//Atualizacoes:
//2026.12.09 - Criada: funcoes do menu Itens do FormNfe do Firenet (Eliminar Todos e Reordenar), ops de firenet/nfes.
unit NfeItensFuncoes;

//##############################################################################
// Menu Itens do FormNfe do Firenet:                                          //
// - excluiritens (registrada): EliminarTodos1Click. Apaga os itens pela      //
//   TBNfeItens (as adicoes da DI vao junto, FK em cascata), recalcula os     //
//   totais (CalcularTotaisNFe) e zera a sequencia.                           //
// - reordenaritens (registrada): Reordenar1Click. Renumera o NFI_SEQUENCIA   //
//   pela ordem do codigo (ReordenarItens do Firenet.Nfes). O Firenet nao     //
//   conferia o status; aqui so com a NF-e em aberto e sem protocolo, porque  //
//   a sequencia e o numero do item no XML ja autorizado.                     //
// As duas devolvem o visualizar da NF-e. O Total Quantidade e somado no      //
// Angus, com os itens que ja estao na tela.                                  //
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet;

function FuncoesItens(DM: TDMFirenet; Req: THorseRequest; const Operacao: String): TJSONObject;

implementation
uses Main, Funcoes, Firenet.Nfes;

const
  PrefixLog='FIRENET.NFE.ITENS: ';

function RetornoErro(const Msg: String): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','S');
  Result.AddPair('token','valido');
  Result.AddPair('msg',Msg);
end;

function FuncoesItens(DM: TDMFirenet; Req: THorseRequest; const Operacao: String): TJSONObject;
//NFE_CODIGO.
var NFE_CODIGO: Integer;
begin
  try
    NFE_CODIGO:=SoNumeros(Req.ContentFields.Field('NFE_CODIGO').AsString);
    if NFE_CODIGO=0 then raise Exception.Create('NF-e não informada.');
    DM.TBNfe.Close;
    DM.TBNfe.ParamByName('codigo').AsInteger:=NFE_CODIGO;
    DM.TBNfe.Open;
    if DM.TBNfe.IsEmpty then raise Exception.Create('NF-e não encontrada.');
    ConferirNfeAberta(DM); //Firenet.Nfes

    DM.TBNfeItens.Close;
    DM.TBNfeItens.Open; //MasterSource = DSNfe.
    if DM.TBNfeItens.IsEmpty then
    raise Exception.Create('Não existe nenhum item nesta NF-e.');

    if Operacao='excluiritens' then
    begin
      FormMain.Logar(PrefixLog+'(excluiritens) NF-e '+NFE_CODIGO.ToString+', '+DM.TBNfeItens.RecordCount.ToString+' itens');
      DM.TBNfeItens.First;
      while not DM.TBNfeItens.IsEmpty do
      DM.TBNfeItens.Delete;
      DM.CalcularTotaisNFe(True); //como no ExcluirItem do Firenet.Nfes, com a TBNfeItens aberta.
      ReordenarItens(DM,NFE_CODIGO); //NFE_SEQUENCIAITEM volta a vazio.
    end else
    if Operacao='reordenaritens' then
    begin
      FormMain.Logar(PrefixLog+'(reordenaritens) NF-e '+NFE_CODIGO.ToString);
      DM.TBNfeItens.Close;
      ReordenarItens(DM,NFE_CODIGO);
    end else
    raise Exception.Create('Recurso não encontrado.');

    DM.TBNfe.Close;
    Result:=Visualizar(DM,Req); //Firenet.Nfes (Req tem o NFE_CODIGO).
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'('+Operacao+') exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

end.
