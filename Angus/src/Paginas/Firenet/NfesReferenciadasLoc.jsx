//Atualizacoes:
//2026.12.09 - Criado: escolhe a chave de acesso da nota referenciada entre as NF-e autorizadas, as compras e os CT-e com chave
//             (op referenciadalocalizar de firenet/nfes), como os botoes NFe, Compra e CT-e do FormNfeReferenciadas do Firenet.
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettChips } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldSearch } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { formatarDataStr2, formatarMoeda, tratarCatch } from '../../Funcoes';

const origens = [
    { valor: 'NFE', rotulo: 'NF-e emitidas' },
    { valor: 'COMPRA', rotulo: 'Compras' },
    { valor: 'CTE', rotulo: 'CT-e' },
];

// props: nfe (NFE_CODIGO, para nao listar a propria nota), origem ('NFE' | 'COMPRA' | 'CTE'), showModal,
//        onCloseModal({ LOC: true, CHAVE }) ou onCloseModal({ LOC: false })
function NfesReferenciadasLoc(props) {
    const { nfe, showModal, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ origem, setOrigem ] = useState(props.origem || 'NFE');
    const [ pesquisa, setPesquisa ] = useState({ TEXTO: '' });
    const [ lista, setLista ] = useState([]);
    const [ carregando, setCarregando ] = useState(false);

    async function buscar(qual = origem) {
        setCarregando(true);
        const formData = new FormData();
        formData.set('op', 'referenciadalocalizar');
        formData.set('empresa', empresaSelecionada.value);
        formData.set('NFE_CODIGO', nfe?.NFE_CODIGO ?? '');
        formData.set('ORIGEM', qual);
        formData.set('PESQUISA', pesquisa.TEXTO ?? '');
        try {
            const response = await Api.post('firenet/nfes', formData);
            if (response.data.erro === 'S') throw response;
            setLista(response.data.msg ?? []);
        } catch (error) {
            tratarCatch('NfesReferenciadasLoc', error, logout);
        }
        setCarregando(false);
    }

    useEffect(() => {
        if (showModal) {
            const inicial = props.origem || 'NFE';
            setOrigem(inicial);
            setLista([]);
            buscar(inicial);
        }
        //eslint-disable-next-line
    }, [showModal]);

    function trocarOrigem(valor) {
        setOrigem(valor);
        setLista([]);
        buscar(valor);
    }

    const rotuloNumero = origem === 'COMPRA' ? 'Nota' : 'Número';
    const rotuloNome = origem === 'NFE' ? 'Cliente' : origem === 'COMPRA' ? 'Fornecedor' : 'Tomador';

    return (
        <PettModal show={showModal} title="Localizar Chave de Acesso" size="lg" position="top" fechar={false}>
            <PettChips className="mb-2" rotulo="Origem da chave" opcoes={origens} valor={origem} onChange={trocarOrigem}/>
            <div className="d-flex gap-1 mb-2">
                <PettFieldSearch size="flex-grow-1" name="TEXTO" value={pesquisa.TEXTO} set={setPesquisa} upper placeholder="Número, nome ou parte da chave"
                    onKeyDown={(e) => { if (e.key === 'Enter') buscar(); }}/>
                <PettButton caption="Filtrar" icone="search" click={() => buscar()}/>
            </div>
            <PettGrid listagem={lista} rowSelect={(linha) => onCloseModal({ LOC: true, CHAVE: linha.CHAVE })} scrollHeight="50vh"
                emptyMessage={carregando ? 'Carregando...' : 'Nada encontrado.'}>
                <PettColumn field="NUMERO" header={rotuloNumero} align="right" alignHeader="right"></PettColumn>
                <PettColumn field="DATA" header="Data" body={(linha) => formatarDataStr2(linha, 'DATA')} align="center" alignHeader="center"></PettColumn>
                <PettColumn field="NOME" header={rotuloNome}></PettColumn>
                <PettColumn field="VALOR" header="Valor" body={(linha) => formatarMoeda(linha, 'VALOR')} align="right" alignHeader="right"></PettColumn>
                <PettColumn field="CHAVE" header="Chave de Acesso" style={{ fontFamily: 'monospace', fontSize: '.85em' }}></PettColumn>
            </PettGrid>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end">
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal({ LOC: false })}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    );
}

export default NfesReferenciadasLoc;
