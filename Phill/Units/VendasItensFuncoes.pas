//Atualizacoes:
//2026.12.09 - Criada: Reordenar e Excluir todos os itens do pedido de venda, ops de firenet/vendas (como na NF-e, NfeItensFuncoes).
unit VendasItensFuncoes;

//##############################################################################
// Itens do pedido de venda:                                                  //
// - excluiritens (registrada): apaga os itens pela TBVendasItens, recalcula  //
//   os totais (CalcularTotaisVenda) e zera a sequencia.                      //
// - reordenaritens (registrada): Reordenar do FormVendas do Firenet; renumera//
//   o VEI_SEQUENCIA pela ordem do codigo (ReordenarItens do Firenet.Vendas). //
// So com o pedido em aberto, como o ExcluirItem. As duas devolvem o          //
// visualizar da venda.                                                       //
//##############################################################################

interface

uses System.SysUtils, System.JSON, Horse, DataModFirenet;

function FuncoesItens(DM: TDMFirenet; Req: THorseRequest; const Operacao: String): TJSONObject;

implementation
uses Main, Funcoes, Firenet.Vendas;

const
  PrefixLog='FIRENET.VENDAS.ITENS: ';

function RetornoErro(const Msg: String): TJSONObject;
begin
  Result:=TJSONObject.Create;
  Result.AddPair('erro','S');
  Result.AddPair('token','valido');
  Result.AddPair('msg',Msg);
end;

function FuncoesItens(DM: TDMFirenet; Req: THorseRequest; const Operacao: String): TJSONObject;
//VED_CODIGO.
var VED_CODIGO: Integer;
begin
  try
    VED_CODIGO:=SoNumeros(Req.ContentFields.Field('VED_CODIGO').AsString);
    if VED_CODIGO=0 then raise Exception.Create('Pedido não informado.');
    DM.TBVendas.Close;
    DM.TBVendas.ParamByName('codigo').AsInteger:=VED_CODIGO;
    DM.TBVendas.Open;
    if DM.TBVendas.IsEmpty then raise Exception.Create('Pedido não encontrado.');
    if DM.TBVendasVED_STATUS.Value<>'A' then
    raise Exception.Create('Este pedido de venda não está em aberto.');

    DM.TBVendasItens.Close;
    DM.TBVendasItens.Open; //MasterSource = DSVendas.
    if DM.TBVendasItens.IsEmpty then
    raise Exception.Create('Não existe nenhum item neste pedido.');

    if Operacao='excluiritens' then
    begin
      FormMain.Logar(PrefixLog+'(excluiritens) pedido '+VED_CODIGO.ToString+', '+DM.TBVendasItens.RecordCount.ToString+' itens');
      DM.TBVendasItens.First;
      while not DM.TBVendasItens.IsEmpty do
      DM.TBVendasItens.Delete;
      DM.CalcularTotaisVenda(True); //como no ExcluirItem do Firenet.Vendas, com a TBVendasItens aberta.
      ReordenarItens(DM,VED_CODIGO); //VED_SEQUENCIAITEM volta a vazio.
    end else
    if Operacao='reordenaritens' then
    begin
      FormMain.Logar(PrefixLog+'(reordenaritens) pedido '+VED_CODIGO.ToString);
      DM.TBVendasItens.Close;
      ReordenarItens(DM,VED_CODIGO);
    end else
    raise Exception.Create('Recurso não encontrado.');

    DM.TBVendas.Close;
    Result:=Visualizar(DM,Req); //Firenet.Vendas (Req tem o VED_CODIGO).
  except on ex:Exception do
    begin
      FormMain.Logar(PrefixLog+'('+Operacao+') exception: '+ex.Message);
      Result:=RetornoErro(ex.Message);
    end;
  end;
end;

end.
