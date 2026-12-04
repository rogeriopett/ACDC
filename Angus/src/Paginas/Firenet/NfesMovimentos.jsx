//Atualizacoes:
//2026.12.04 - Criado: contas a receber (LocalizarNotanoContasaReceber1Click) e movimentacoes do estoque
//             (LocalizarNotaNaMovimentacaoDoEstoque1Click) da NF-e, como no FormNfe do Firenet (ops receber e estoque); o clique na
//             linha abre o registro (/receber/:id ou /estoque/:id).
import { useContext, useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { formatarDataStr2, formatarMoeda, tratarCatch } from '../../Funcoes';

const statusReceber = { A: 'ABERTO', B: 'BAIXADO', C: 'CANCELADO', P: 'PRÉ-BAIXADO' };

// props: showModal, onCloseModal(), nfe (NFE_CODIGO), tipo ('receber' | 'estoque').
function NfesMovimentos(props) {
    const { showModal, onCloseModal, nfe, tipo } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const navigate = useNavigate();
    const [ registros, setRegistros ] = useState([]);
    const [ carregando, setCarregando ] = useState(false);
    const receber = tipo === 'receber';

    useEffect(() => {
        if (!showModal || !nfe?.NFE_CODIGO) return;
        setRegistros([]);
        setCarregando(true);
        (async () => {
            try {
                const formData = new FormData();
                formData.set('op', tipo);
                formData.set('empresa', empresaSelecionada.value);
                formData.set('NFE_CODIGO', nfe.NFE_CODIGO);
                const response = await Api.post('firenet/nfes', formData);
                if (response.data.erro === 'S') throw response;
                setRegistros(response.data.msg ?? []);
            } catch (error) {
                tratarCatch('NfesMovimentos ' + tipo, error, logout);
                onCloseModal();
            }
            setCarregando(false);
        })();
        //eslint-disable-next-line
    }, [showModal, nfe?.NFE_CODIGO, tipo]);

    function abrir(registro) {
        onCloseModal();
        if (receber) navigate('/receber/' + registro.REE_CODIGO);
        else navigate('/estoque/' + registro.EST_CODIGO);
    }

    const titulo = (receber ? 'Contas a receber da NF-e ' : 'Movimentações do estoque da NF-e ') + (nfe?.NFE_CODIGO ?? '');

    return (
        <PettModal show={showModal} title={titulo} fechar={false} size="lg">
            <PettIf condicional={!carregando && registros.length === 0}>
                <div className="p-3 text-center">{receber ? 'Nenhuma conta a receber desta NF-e.' : 'Nenhuma movimentação do estoque desta NF-e.'}</div>
            </PettIf>
            <PettIf condicional={receber && registros.length > 0}>
                <PettGrid listagem={registros} rowSelect={abrir}>
                    <PettColumn field="REE_CODIGO" header="Código"></PettColumn>
                    <PettColumn field="REE_NUMDOCTO" header="Num. Docto"></PettColumn>
                    <PettColumn field="REE_DTVENCIMENTO" header="Vencimento" body={(row) => formatarDataStr2(row, 'REE_DTVENCIMENTO')} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="REE_VALOR" header="Valor" body={(row) => formatarMoeda(row, 'REE_VALOR')} align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="REE_DTPAGAMENTO" header="Pagamento" body={(row) => formatarDataStr2(row, 'REE_DTPAGAMENTO')} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="REE_VALORPAGO" header="Valor Pago" body={(row) => formatarMoeda(row, 'REE_VALORPAGO')} align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="REE_STATUS" header="Status" body={(row) => statusReceber[row.REE_STATUS] ?? row.REE_STATUS} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="CLI_NOME" header="Cliente"></PettColumn>
                </PettGrid>
            </PettIf>
            <PettIf condicional={!receber && registros.length > 0}>
                <PettGrid listagem={registros} rowSelect={abrir}>
                    <PettColumn field="EST_CODIGO" header="Código"></PettColumn>
                    <PettColumn field="EST_DATA" header="Data" body={(row) => formatarDataStr2(row, 'EST_DATA')} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="EST_PRODUTO" header="Produto" align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="PRO_NOME" header="Descrição"></PettColumn>
                    <PettColumn field="EST_TRANSACAO" header="E/S" body={(row) => row.EST_TRANSACAO === 'E' ? 'ENTRADA' : 'SAÍDA'} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="EST_QUANTIDADE" header="Quantidade" align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="EST_ESTOQUEANTERIOR" header="Anterior" align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="EST_ESTOQUEPOSTERIOR" header="Posterior" align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="EST_VALORUNIT" header="Valor Unit." body={(row) => formatarMoeda(row, 'EST_VALORUNIT')} align="right" alignHeader="right"></PettColumn>
                </PettGrid>
            </PettIf>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end">
                    <PettButton caption="Fechar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    );
}

export default NfesMovimentos;
