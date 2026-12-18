//Atualizacoes:
//2026.12.18 - Criado a partir do FormChecklistsItens do Firenet (ops iteminserir/itematualizar/itemexcluir de firenet/checklists):
//             descricao e status do item. Devolve o checklist atualizado.
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { selectAtivoInativo } from '../../Combox';
import { tratarCatch } from '../../Funcoes';

function ChecklistsItens(props) {
    const { showModal, onCloseModal, checklist, item } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ registro, setRegistro ] = useState({});

    const novo = !item?.CKI_CODIGO;

    // item existente: os dados da linha; novo: padroes do TBChecklistsItensAfterInsert do Firenet.
    useEffect(() => {
        if (!showModal) return;
        setRegistro(novo ? { CKI_CODIGO: '', CKI_DESCRICAO: '', CKI_STATUS: 'A' } : { ...item });
        //eslint-disable-next-line
    }, [showModal, item]);

    async function enviar(op, campos) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('CHK_CODIGO', checklist.CHK_CODIGO);
        for (const campo in campos) formData.set(campo, campos[campo] ?? '');
        try {
            const response = await Api.post('firenet/checklists', formData);
            if (response.data.erro === 'S') throw response;
            onCloseModal(response.data.msg);
        } catch (error) {
            tratarCatch('ChecklistsItens ' + op, error, logout);
        }
    }

    const salvar = () => enviar(novo ? 'iteminserir' : 'itematualizar', {
        CKI_CODIGO: registro.CKI_CODIGO,
        CKI_DESCRICAO: registro.CKI_DESCRICAO,
        CKI_STATUS: registro.CKI_STATUS,
    });

    async function excluir() {
        if (!await PettMensagem.confirmar('Eliminar item?', 'Eliminar o item selecionado?')) return;
        enviar('itemexcluir', { CKI_CODIGO: registro.CKI_CODIGO });
    }

    return <>
        <PettModal show={showModal} title={(novo ? 'Incluir item no checklist ' : 'Item do checklist ') + checklist.CHK_CODIGO} size="md" fechar={false}>
            <div className="row g-1 mb-1">
                <PettFieldText size="col-9" label="DESCRIÇÃO" name="CKI_DESCRICAO" value={registro.CKI_DESCRICAO} set={setRegistro} length="50"/>
                <PettFieldDrop size="col-3" label="STATUS" name="CKI_STATUS" value={registro.CKI_STATUS} set={setRegistro} options={selectAtivoInativo}/>
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettIf condicional={!novo}>
                        <PettButton caption="Excluir" icone="minus" click={excluir} className="me-auto"/>
                    </PettIf>
                    <PettButton caption="Salvar" icone="checkmark" click={salvar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal(null)}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    </>
}

export default ChecklistsItens;
