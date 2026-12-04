//Atualizacoes:
//2026.12.01 - Criado: baixa do boleto (FormBoletosBaixar do Firenet; op baixar do Phill). O vendedor e o do lancamento no fluxo de caixa.
//2026.12.02 - Vendedor padrao: o do usuario logado (useVendedorUsuario), como no Firenet; sem ele, o da primeira conta a receber.
import { useContext, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldMoney } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useLocalizar, VENDEDORES } from '../../Hooks/useLocalizar';
import { useVendedorUsuario } from '../../Hooks/useVendedorUsuario';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { formatarDataFb, formatarDataStr, tratarCatch } from '../../Funcoes';

const mapaVendedores = { VENDEDOR: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };

// props: boleto; onCloseModal(registro) devolve o boleto baixado, ou nada ao cancelar.
function BoletosBaixar(props) {
    const { showModal, boleto, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const [ showVendedoresLoc, setShowVendedoresLoc ] = useState(false);
    // FormCreate do FormBoletosBaixar: pagamento hoje e valor pago = valor total.
    // Vendedor: o do usuario logado (DM.UsuarioVendedor do Firenet) e, enquanto ele nao chega ou se o usuario nao for
    // vendedor, o da primeira conta a receber do boleto.
    const [ baixa, setBaixa ] = useState({
        BOL_DTPAGAMENTO: formatarDataFb(new Date()),
        BOL_VALORPAGO: boleto.BOL_VALORTOTAL ?? 0,
        VENDEDOR: (boleto.ITENS && boleto.ITENS.length > 0) ? (boleto.ITENS[0].REE_VENDEDOR ?? '') : '',
        VEN_NOME: '',
    });
    useVendedorUsuario((v) => setBaixa(prev => ({ ...prev, VENDEDOR: v.VEN_CODIGO, VEN_NOME: v.VEN_NOME })));

    async function baixar() {
        const confirmou = await PettMensagem.confirmar('Baixar boleto?', 'Confirma a baixa do boleto '+boleto.BOL_CODIGO+'?');
        if (!confirmou) return;

        const formData = new FormData();
        formData.set('op', 'baixar');
        formData.set('empresa', empresaSelecionada.value);
        formData.set('BOL_CODIGO', boleto.BOL_CODIGO);
        formData.set('BOL_DTPAGAMENTO', formatarDataFb(baixa.BOL_DTPAGAMENTO));
        formData.set('BOL_VALORPAGO', baixa.BOL_VALORPAGO ?? '');
        formData.set('VENDEDOR', baixa.VENDEDOR ?? '');
        PettMensagem.carregando('Processando...', 'Baixando o boleto...');
        try {
            const response = await Api.post('firenet/boletos', formData);
            if (response.data.erro === 'S') throw response;
            PettMensagem.fechar();
            PettMensagem.sucesso('Yessss!', 'Boleto baixado com sucesso.');
            onCloseModal(response.data.msg);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('BoletosBaixar baixar', error, logout);
        }
    }

    return <>
        <PettModal show={showModal} title="Baixar Boleto" fechar={false} size="md">
            <div className="row g-1 mb-1">
                <PettFieldText size="col-4" label="BOLETO" name="BOL_CODIGO" value={boleto.BOL_CODIGO} readOnly disabled/>
                <PettFieldText size="col-8" label="CLIENTE" name="BOL_NOME" value={boleto.BOL_NOME} readOnly disabled/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldText size="col-6" label="VENCIMENTO" name="BOL_DTVENCIMENTO" value={formatarDataStr(boleto.BOL_DTVENCIMENTO)} readOnly disabled/>
                <PettFieldMoney size="col-6" label="VALOR TOTAL" name="BOL_VALORTOTAL" value={boleto.BOL_VALORTOTAL} readOnly disabled/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldDate size="col-6" label="DATA PAGAMENTO" name="BOL_DTPAGAMENTO" value={baixa.BOL_DTPAGAMENTO} set={setBaixa}/>
                <PettFieldMoney size="col-6" label="VALOR PAGO" name="BOL_VALORPAGO" value={baixa.BOL_VALORPAGO} set={setBaixa}/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldLoc size="col-4" label="VENDEDOR" name="VENDEDOR" value={baixa.VENDEDOR} set={setBaixa} keyfilter="int" onClick={() => setShowVendedoresLoc(true)} onBlur={(e) => localizar(VENDEDORES, e.target.value, setBaixa, mapaVendedores)}/>
                <PettFieldText size="col-8" label="NOME VENDEDOR" name="VEN_NOME" value={baixa.VEN_NOME} readOnly disabled/>
            </div>
            <small className="text-muted">Se o valor pago for maior que o total, a diferença vai para a primeira conta a receber. A entrada é lançada no fluxo de caixa da conta do boleto.</small>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Baixar" icone="checkmark" click={baixar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <VendedoresLoc showModal={showVendedoresLoc} onCloseModal={(data) => { selecionar(data, setBaixa, mapaVendedores); setShowVendedoresLoc(false); }}/>
    </>
}

export default BoletosBaixar;
