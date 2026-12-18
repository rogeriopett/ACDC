//Atualizacoes:
//2026.12.18 - Criado a partir do FormServicosCheck do Firenet (ops checklists, checkcriar, checkatualizar e checkexcluir de
//             firenet/servicos): criar o checklist da OS a partir de um cadastro, alterar status e observacoes de cada item
//             (clique na linha) e excluir o checklist. Devolve a OS atualizada ao fechar.
//2026.12.18 - Status com a descricao (nenhum, ok, alerta, defeito) na grade, em badge (cinza, verde, laranja e vermelho).
//2026.12.18 - Criar com checklist na OS pergunta com Sim (substitui os itens atuais), Nao (so acrescenta) e Cancelar.
import { useContext, useEffect, useState } from 'react';

import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { selectStatusChecklist } from '../../Combox';
import { tratarCatch } from '../../Funcoes';

// status do item em badge, com a cor do selectStatusChecklist.
const badgeStatus = (rowData) => {
    const opcao = selectStatusChecklist.find((o) => o.value===rowData.SCK_STATUS);
    return opcao ? <PettBadge variant={opcao.cor}>{opcao.label}</PettBadge> : rowData.SCK_STATUS;
};

function ServicosCheck(props) {
    const { showModal, onCloseModal, servico } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ dados, setDados ] = useState(null);           // OS devolvida pelo Phill depois de cada mudanca
    const [ checklists, setChecklists ] = useState([]);   // cadastros de checklist (op checklists)
    const [ escolha, setEscolha ] = useState({ CHK_CODIGO: '' });
    const [ item, setItem ] = useState(null);             // linha em edicao
    const [ perguntar, setPerguntar ] = useState(false);  // pergunta se substitui o checklist atual

    const os = dados ?? servico;
    const itens = os.CHECK ?? [];
    const podeAlterar = os.SER_STATUS !== 'B';

    useEffect(() => {
        if (!showModal) return;
        setDados(null);
        setItem(null);
        carregarChecklists();
        //eslint-disable-next-line
    }, [showModal]);

    async function post(op, campos) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        for (const campo in campos) formData.set(campo, campos[campo] ?? '');
        const response = await Api.post('firenet/servicos', formData);
        if (response.data.erro === 'S') throw response;
        return response.data.msg;
    }

    async function carregarChecklists() {
        try {
            const lista = await post('checklists', {});
            setChecklists(lista ?? []);
        } catch (error) {
            tratarCatch('ServicosCheck checklists', error, logout);
        }
    }

    const opcoesChecklist = checklists.map(c => ({ value: String(c.CHK_CODIGO), label: c.CHK_DESCRICAO + ' (' + c.ITENS + ' itens)' }));

    // CriarChecklist1Click: com checklist na OS, pergunta se substitui (Sim apaga os itens atuais; Nao so acrescenta).
    function criar() {
        if (!escolha.CHK_CODIGO) {
            PettMensagem.aviso('Atenção!', 'Escolha o checklist.');
            return;
        }
        if (itens.length > 0) setPerguntar(true); else enviarCriar('N');
    }

    async function enviarCriar(substituir) {
        setPerguntar(false);
        try {
            setDados(await post('checkcriar', { SER_CODIGO: os.SER_CODIGO, CHK_CODIGO: escolha.CHK_CODIGO, SUBSTITUIR: substituir }));
            setItem(null);
        } catch (error) {
            tratarCatch('ServicosCheck checkcriar', error, logout);
        }
    }

    async function excluirChecklist() {
        if (!await PettMensagem.confirmar('Excluir checklist', 'Deseja excluir o checklist desta OS?')) return;
        try {
            setDados(await post('checkexcluir', { SER_CODIGO: os.SER_CODIGO }));
            setItem(null);
        } catch (error) {
            tratarCatch('ServicosCheck checkexcluir', error, logout);
        }
    }

    async function salvarItem() {
        try {
            setDados(await post('checkatualizar', {
                SER_CODIGO: os.SER_CODIGO,
                SCK_CODIGO: item.SCK_CODIGO,
                SCK_STATUS: item.SCK_STATUS,
                SCK_OBSERVACOES: item.SCK_OBSERVACOES,
            }));
            setItem(null);
        } catch (error) {
            tratarCatch('ServicosCheck checkatualizar', error, logout);
        }
    }

    return <>
        <PettModal show={showModal} title={'Checklist da OS ' + os.SER_CODIGO} size="lg" fechar={false}>
            <PettIf condicional={podeAlterar}>
                <div className="row g-1 mb-2 align-items-end">
                    <PettFieldDrop size="col-md-8 col-12" label="CHECKLIST" name="CHK_CODIGO" value={escolha.CHK_CODIGO} set={setEscolha} options={opcoesChecklist}/>
                    <div className="col-md-4 col-12 d-flex gap-1">
                        <PettButton caption="Criar" icone="plus" click={criar}/>
                        <PettButton caption="Excluir Checklist" icone="trash_can" click={excluirChecklist} condicional={itens.length > 0}/>    
                    </div>
                </div><hr/>
            </PettIf>

            <PettIf condicional={!!item}>
                <div className="mb-2">
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-md-9 col-12" label="ITEM" name="CKI_DESCRICAO" value={item?.CKI_DESCRICAO} readOnly disabled/>
                        <PettFieldDrop size="col-md-3 col-12" label="STATUS" name="SCK_STATUS" value={item?.SCK_STATUS} set={setItem} options={selectStatusChecklist}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldTextArea size="col-12" label="OBSERVAÇÕES" name="SCK_OBSERVACOES" value={item?.SCK_OBSERVACOES} set={setItem} rows="3"/>
                    </div>
                    <div className="d-flex gap-1 justify-content-end">
                        <PettButton caption="Salvar" icone="checkmark" click={salvarItem}/>
                        <PettButton caption="Cancelar" icone="cancel" click={() => setItem(null)}/>
                    </div>
                </div>
            </PettIf>

            <PettGrid listagem={itens} rowSelect={(linha) => { if (podeAlterar) setItem({ ...linha, SCK_OBSERVACOES: linha.SCK_OBSERVACOES ?? '' }); }}>
                <PettColumn field="CKI_DESCRICAO" header="Descrição"></PettColumn>
                <PettColumn field="SCK_STATUS" header="Status" body={badgeStatus} align="center" alignHeader="center"></PettColumn>
                <PettColumn field="SCK_OBSERVACOES" header="Observações"></PettColumn>
            </PettGrid>
            <PettIf condicional={itens.length === 0}>
                <div className="mt-2">Esta OS não tem checklist.</div>
            </PettIf>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end">
                    
                    <PettButton caption="Fechar" icone="cancel" click={() => onCloseModal(dados)}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={perguntar} title="Criar checklist" size="sm" fechar={false}>
            <div>A OS já tem um checklist. Deseja substituí-lo?</div>
            <div className="mt-2 small">Sim: elimina os itens atuais e inclui os do checklist selecionado. Não: só inclui os itens do checklist selecionado.</div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Sim" icone="checkmark" click={() => enviarCriar('S')}/>
                    <PettButton caption="Não" icone="plus" click={() => enviarCriar('N')}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => setPerguntar(false)}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    </>
}

export default ServicosCheck;
