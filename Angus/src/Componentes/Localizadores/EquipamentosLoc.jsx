//Atualizacoes:
//2026.12.18 - Criado a partir do FormEquipamentosLoc do Firenet (rota firenet/equipamentos): filtros por codigo, cliente,
//             descricao, marca, modelo e serie/placa; so os equipamentos ativos. Prop cliente: so os equipamentos dele.
import { useContext, useEffect } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { AuthContext } from '../../Contextos/Auth';
import { useListagem } from '../../Hooks/useListagem';
import { usePesquisaSalva } from '../../Hooks/usePesquisaSalva';
import Sentinela from '../Sentinela';

const pesquisaVazia = { EQP_CODIGO: '', CLI_NOME: '', EQP_DESCRICAO: '', EQP_MARCA: '', EQP_MODELO: '', EQP_SERIE: '', EQP_STATUS: 'A' };

function EquipamentosLoc(props) {
    const { logout } = useContext(AuthContext);
    const { listagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/equipamentos', 'EquipamentosLoc listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('EquipamentosLoc', pesquisaVazia);
    // o cliente da prop vai em toda pesquisa e nao e gravado.
    const filtros = (p) => ({ ...p, EQP_CLIENTE: props.cliente ?? '' });
    // grava a pesquisa (ultima pesquisa do usuario, SQLS) e lista.
    const pesquisar = () => { gravarPesquisa(pesquisa); listar(filtros(pesquisa), true); };

    const hPesquisar = () => { pesquisar(); }

    useEffect(() => {
        // lista so quando o modal abre.
        if (props.showModal) listar(filtros(carregarPesquisa()), true);
        //eslint-disable-next-line
    },[props.showModal]);

    function reset() {
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        listar(filtros(pesquisaVazia), true);
    };

    const localizarKeyDown = (e) => {
        if (e.keyCode === 13) {
            pesquisar();
        }
    }

    function cancelar() {
        props.onCloseModal({ LOC: false });
    }

    const onRowSelect = (item) => {
        props.onCloseModal({ LOC: true, ...item });
    };

    return <>
        <PettModal show={props.showModal} size="xl" position="top" title="Localizar Equipamentos..." onHide={cancelar}>
            <div className="row g-1">
                <PettFieldText size="col-lg-2 col-md-3 col-sm-4 mb-1" label="CÓDIGO" name="EQP_CODIGO" value={pesquisa.EQP_CODIGO} set={setPesquisa} onKeyDown={(e) => localizarKeyDown(e)} keyfilter="int"/>
                <PettFieldText size="col-lg-4 col-md-9 col-sm-8 mb-1" label="NOME CLIENTE" name="CLI_NOME" value={pesquisa.CLI_NOME} set={setPesquisa} onKeyDown={(e) => localizarKeyDown(e)} disabled={!!props.cliente} readOnly={!!props.cliente}/>
                <PettFieldText size="col-lg-6 col-md-12 col-sm-12 mb-1" label="DESCRIÇÃO" name="EQP_DESCRICAO" value={pesquisa.EQP_DESCRICAO} set={setPesquisa} onKeyDown={(e) => localizarKeyDown(e)}/>
                <PettFieldText size="col-lg-4 col-md-4 col-sm-12 mb-1" label="MARCA" name="EQP_MARCA" value={pesquisa.EQP_MARCA} set={setPesquisa} onKeyDown={(e) => localizarKeyDown(e)}/>
                <PettFieldText size="col-lg-4 col-md-4 col-sm-12 mb-1" label="MODELO" name="EQP_MODELO" value={pesquisa.EQP_MODELO} set={setPesquisa} onKeyDown={(e) => localizarKeyDown(e)}/>
                <PettFieldText size="col-lg-4 col-md-4 col-sm-12 mb-1" label="SÉRIE / PLACA" name="EQP_SERIE" value={pesquisa.EQP_SERIE} set={setPesquisa} onKeyDown={(e) => localizarKeyDown(e)}/>
                <div className="col-12">
                    <div className="box shadow-sm">
                        <PettButton caption="Filtrar" icone="search" click={hPesquisar} />
                        <PettButton caption="Limpar" icone="reset" click={reset} />
                    </div>
                </div>
            </div>

            <PettGrid className="mt-4" listagem={listagem} rowSelect={onRowSelect}>
                <PettColumn field="EQP_CODIGO" header="Código" sortable></PettColumn>
                <PettColumn field="EQP_DESCRICAO" header="Descrição" sortable></PettColumn>
                <PettColumn field="EQP_MARCA" header="Marca" sortable></PettColumn>
                <PettColumn field="EQP_MODELO" header="Modelo" sortable></PettColumn>
                <PettColumn field="EQP_SERIE" header="Série / Placa" sortable></PettColumn>
                <PettColumn field="CLI_NOME" header="Cliente" sortable></PettColumn>
            </PettGrid>
            <Sentinela onIntersect={() => carregarMais('listar', filtros(pesquisa))} carregando={carregando} final={final} length={listagem.length} erro={erro} />

            <PettModal.Footer>
                <PettButton caption="Cancelar" icone="cancel" click={cancelar} />
            </PettModal.Footer>
        </PettModal>
    </>
}

export default EquipamentosLoc;
