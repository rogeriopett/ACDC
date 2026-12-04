//Atualizacoes:
//2026.11.30 - Criado (cadastro de Regras Fiscais), no modelo do ViasLoc: regras fiscais (firenet/regrasfiscais).
//2026.12.04 - Lista quando o modal abre (useEffect no showModal); antes listava ao montar a tela, mesmo com o modal fechado.
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { AuthContext } from '../../Contextos/Auth';
import { useListagem } from '../../Hooks/useListagem';
import Sentinela from '../Sentinela';

function RegrasFiscaisLoc(props) {
    const { logout } = useContext(AuthContext);
    const { listagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/regrasfiscais', 'RegrasFiscaisLoc listar', logout);
    const [ pesquisa, setPesquisa ] = useState({ RGF_CODIGO: '', RGF_DESCRICAO: '' });

    const hPesquisar = () => { listar(pesquisa, true); }

    useEffect(() => {
        // lista so quando o modal abre (montado na tela, ele ficava fechado e listava a toa).
        if (props.showModal) listar(pesquisa, true);
        //eslint-disable-next-line
    },[props.showModal]);

    function reset() {
        const pesquisaVazia = { RGF_CODIGO: '', RGF_DESCRICAO: '' };
        setPesquisa(pesquisaVazia);
        listar(pesquisaVazia, true);
    };

    const localizarKeyDown = (e) => {
        if (e.keyCode === 13) {
            listar(pesquisa,true);
        }
    }

    function cancelar() {
        props.onCloseModal({ LOC: false });
    }

    function selecionar(item) {
        props.onCloseModal({ LOC: true, ...item });
    }

    return <>
        <PettModal show={props.showModal} size="lg" position="top" title="Localizar Regras Fiscais..." onHide={cancelar}>
            <div className="row g-1">
                <PettFieldText size="col-2 mb-1" label="CÓDIGO" name="RGF_CODIGO" value={pesquisa.RGF_CODIGO} set={setPesquisa} onKeyDown={(e) => localizarKeyDown(e)} keyfilter="int"/>
                <PettFieldText size="col-10 mb-1" label="DESCRIÇÃO" name="RGF_DESCRICAO" value={pesquisa.RGF_DESCRICAO} set={setPesquisa} onKeyDown={(e) => localizarKeyDown(e)}/>
                <div className="col-12">
                    <div className="box shadow-sm">
                        <PettButton caption="Filtrar" icone="search" click={hPesquisar} />
                        <PettButton caption="Limpar" icone="reset" click={reset} />
                    </div>
                </div>
            </div>

            <PettGrid className="mt-4" listagem={listagem} rowSelect={selecionar}>
                <PettColumn field="RGF_CODIGO" header="Código" sortable></PettColumn>
                <PettColumn field="RGF_DESCRICAO" header="Descrição" sortable></PettColumn>
                <PettColumn field="RGF_CLASSTRIBIBSCBS" header="ClassTrib IBS/CBS" sortable></PettColumn>
                <PettColumn field="RGF_CLASSTRIBIS" header="ClassTrib IS" sortable></PettColumn>
            </PettGrid>
            <Sentinela onIntersect={() => carregarMais('listar', pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />

            <PettModal.Footer>
                <PettButton caption="Cancelar" icone="cancel" click={cancelar} />
            </PettModal.Footer>
        </PettModal>
    </>
}

export default RegrasFiscaisLoc;
