//Atualizacoes:
//2026.12.04 - Criado: contas a receber (LocalizarNotanoContasaReceber1Click) e movimentacoes do estoque
//             (LocalizarNotaNaMovimentacaoDoEstoque1Click) da NF-e, como no FormNfe do Firenet (ops receber e estoque); o clique na
//             linha abre o registro (/receber/:id ou /estoque/:id).
//2026.12.07 - Serve tambem a venda (props endpoint, chave e documento; ops receber e estoque de firenet/vendas).
//2026.12.09 - Status das contas a receber em PettBadge (aberto azul, baixado verde, cancelado vermelho, pre-baixado laranja).
import { useContext, useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';

import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { formatarDataStr2, formatarMoeda, tratarCatch } from '../../Funcoes';

const statusReceber = {
    A: { rotulo: 'ABERTO', cor: 'blue' },
    B: { rotulo: 'BAIXADO', cor: 'green' },
    C: { rotulo: 'CANCELADO', cor: 'red' },
    P: { rotulo: 'PRÉ-BAIXADO', cor: 'orange' },
};

const badgeStatus = (row) => {
    const s = statusReceber[row.REE_STATUS];
    return s ? <PettBadge variant={s.cor} contador={false}>{s.rotulo}</PettBadge> : (row.REE_STATUS ?? '');
};

// props: showModal, onCloseModal(), tipo ('receber' | 'estoque') e o documento:
//  NF-e: nfe (NFE_CODIGO);
//  outros: endpoint (ex.: 'firenet/vendas'), chave (ex.: { VED_CODIGO: 1 }) e documento (texto do titulo, ex.: 'do pedido 1').
function NfesMovimentos(props) {
    const { showModal, onCloseModal, nfe, tipo } = props;
    const endpoint = props.endpoint ?? 'firenet/nfes';
    const chave = props.chave ?? { NFE_CODIGO: nfe?.NFE_CODIGO };
    const documento = props.documento ?? ('da NF-e ' + (nfe?.NFE_CODIGO ?? ''));
    const codigo = Object.values(chave)[0];
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const navigate = useNavigate();
    const [ registros, setRegistros ] = useState([]);
    const [ carregando, setCarregando ] = useState(false);
    const receber = tipo === 'receber';

    useEffect(() => {
        if (!showModal || !codigo) return;
        setRegistros([]);
        setCarregando(true);
        (async () => {
            try {
                const formData = new FormData();
                formData.set('op', tipo);
                formData.set('empresa', empresaSelecionada.value);
                for (const c in chave) formData.set(c, chave[c] ?? '');
                const response = await Api.post(endpoint, formData);
                if (response.data.erro === 'S') throw response;
                setRegistros(response.data.msg ?? []);
            } catch (error) {
                tratarCatch('NfesMovimentos ' + tipo, error, logout);
                onCloseModal();
            }
            setCarregando(false);
        })();
        //eslint-disable-next-line
    }, [showModal, endpoint, codigo, tipo]);

    function abrir(registro) {
        onCloseModal();
        if (receber) navigate('/receber/' + registro.REE_CODIGO);
        else navigate('/estoque/' + registro.EST_CODIGO);
    }

    const titulo = (receber ? 'Contas a receber ' : 'Movimentações do estoque ') + documento;

    return (
        <PettModal show={showModal} title={titulo} fechar={false} size="lg">
            <PettIf condicional={!carregando && registros.length === 0}>
                <div className="p-3 text-center">{receber ? 'Nenhuma conta a receber encontrada.' : 'Nenhuma movimentação do estoque encontrada.'}</div>
            </PettIf>
            <PettIf condicional={receber && registros.length > 0}>
                <PettGrid listagem={registros} rowSelect={abrir}>
                    <PettColumn field="REE_CODIGO" header="Código"></PettColumn>
                    <PettColumn field="REE_NUMDOCTO" header="Num. Docto"></PettColumn>
                    <PettColumn field="REE_DTVENCIMENTO" header="Vencimento" body={(row) => formatarDataStr2(row, 'REE_DTVENCIMENTO')} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="REE_VALOR" header="Valor" body={(row) => formatarMoeda(row, 'REE_VALOR')} align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="REE_DTPAGAMENTO" header="Pagamento" body={(row) => formatarDataStr2(row, 'REE_DTPAGAMENTO')} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="REE_VALORPAGO" header="Valor Pago" body={(row) => formatarMoeda(row, 'REE_VALORPAGO')} align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="REE_STATUS" header="Status" body={badgeStatus} align="center" alignHeader="center"></PettColumn>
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
