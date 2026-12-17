//Atualizacoes:
//2026.12.02 - Criado: localizador dos vendedores da base de uma empresa, para o admin ligar o usuario ao vendedor (USUEMP.USE_VENDEDOR).
//             Usa a op vendedores de admin/usuariosempresas (ate 50, pelo codigo ou parte do nome).
//2026.12.17 - Badges do Bootstrap (span com className="badge") trocados pelo PettBadge.
import { useContext, useEffect, useState } from 'react';

import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { tratarCatch } from '../../Funcoes';

// vendedores da base da empresa (EMP_CODIGO) pela pesquisa (codigo exato ou parte do nome).
async function pesquisarVendedores(empresa, pesquisa) {
    const formData = new FormData();
    formData.set('op', 'vendedores');
    formData.set('USE_EMPRESA', empresa ?? '');
    formData.set('pesquisa', pesquisa ?? '');
    const response = await Api.post('admin/usuariosempresas', formData);
    if (response.data.erro === 'S') throw response;
    return response.data.msg ?? [];
}

// vendedor pelo codigo (para o onBlur do campo): devolve o registro ou null.
export async function buscarVendedorEmpresa(empresa, codigo) {
    const lista = await pesquisarVendedores(empresa, String(codigo));
    return lista.find((v) => String(v.VEN_CODIGO) === String(codigo)) ?? null;
}

// props: showModal, empresa (EMP_CODIGO), onCloseModal({ LOC: true, ...vendedor } ou { LOC: false }).
function VendedoresEmpresaLoc(props) {
    const { showModal, empresa, onCloseModal } = props;
    const { logout } = useContext(AuthContext);
    const [ pesquisa, setPesquisa ] = useState({ VEN_NOME: '' });
    const [ listagem, setListagem ] = useState([]);

    async function listar(filtro) {
        try {
            setListagem(await pesquisarVendedores(empresa, filtro.VEN_NOME));
        } catch (error) {
            tratarCatch('VendedoresEmpresaLoc listar', error, logout);
        }
    }

    useEffect(() => {
        if (showModal && empresa) listar(pesquisa);
        //eslint-disable-next-line
    },[showModal, empresa]);

    function reset() {
        const vazia = { VEN_NOME: '' };
        setPesquisa(vazia);
        listar(vazia);
    }

    const bodyStatus = (rowData) => rowData.VEN_STATUS === 'I'
        ? <PettBadge variant="red">INATIVO</PettBadge>
        : <PettBadge variant="green">ATIVO</PettBadge>;

    return (
        <PettModal show={showModal} title="Localizar Vendedores da Empresa..." size="lg" fechar={false}>
            <div className="container limit-width d-flex gap-1 mb-2 p-0">
                <PettFieldText size="flex-grow-1" label="CÓDIGO OU NOME" name="VEN_NOME" value={pesquisa.VEN_NOME} set={setPesquisa} onKeyDown={(e) => { if (e.key === 'Enter') listar(pesquisa); }}/>
                <PettButton caption="Filtrar" icone="search" click={() => listar(pesquisa)}/>
                <PettButton caption="Limpar" icone="reset" click={reset}/>
            </div>

            <PettGrid listagem={listagem} rowSelect={(registro) => onCloseModal({ LOC: true, ...registro })}>
                <PettColumn field="VEN_CODIGO" header="Código" sortable></PettColumn>
                <PettColumn field="VEN_NOME" header="Nome" sortable></PettColumn>
                <PettColumn field="VEN_STATUS" header="Status" body={bodyStatus} align="center" alignHeader="center"></PettColumn>
            </PettGrid>
            <div className="small text-muted mt-1">Mostra até 50 vendedores. Use a pesquisa para achar os outros.</div>

            <PettModal.Footer>
                <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal({ LOC: false })}/>
            </PettModal.Footer>
        </PettModal>
    );
}

export default VendedoresEmpresaLoc;
