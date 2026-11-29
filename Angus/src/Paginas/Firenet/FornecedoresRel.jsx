//Atualizacoes:
//2026.11.29 - Criado: relatorios de fornecedores do Firenet (FornecedoresRel, rel01 e rel02 do Phill).
import { useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { useLocalizar, ATIVIDADES } from '../../Hooks/useLocalizar';
import { useRelatorio } from '../../Hooks/useRelatorio';
import AtividadesLoc from '../../Componentes/Localizadores/AtividadesLoc';
import { formatarDataFb, primeiroDiaMes, ultimoDiaMes } from '../../Funcoes';

const mapaAtividades = { FOR_ATIVIDADE: 'ATI_CODIGO', ATI_DESCRICAO: 'ATI_DESCRICAO' };

// mesma ordem do FornecedoresRel do Firenet. campos: filtros habilitados em cada relatorio (datas e status valem para todos).
const relatorios = [
    { value: 'rel01', label: 'Fornecedores',              campos: [] },
    { value: 'rel02', label: 'Fornecedores por atividade', campos: ['atividade'] },
];

const selectStatus = [
    { value: 'TODOS', label: 'TODOS' },
    { value: 'ATIVOS', label: 'ATIVOS' },
    { value: 'INATIVOS', label: 'INATIVOS' },
];

function FornecedoresRel(props) {
    const { showModal, onCloseModal } = props;
    const { localizar, selecionar } = useLocalizar();
    const { imprimir } = useRelatorio('firenet/fornecedores', 'FornecedoresRel imprimir');
    const [ showAtividadesLoc, setShowAtividadesLoc ] = useState(false);
    const [ filtros, setFiltros ] = useState({
        CODIGO: 'rel01',
        DATAINICIAL: formatarDataFb(primeiroDiaMes()),
        DATAFINAL: formatarDataFb(ultimoDiaMes()),
        FOR_STATUS: 'TODOS',
        FOR_ATIVIDADE: '',
        ATI_DESCRICAO: '',
    });

    const campos = (relatorios.find(item => item.value === filtros.CODIGO) || relatorios[0]).campos;
    const desabilitar = (campo) => !campos.includes(campo);

    function gerar() {
        // op = rel01/rel02 (o useRelatorio manda op=relatorio, e o campo op daqui substitui).
        imprimir({
            op: filtros.CODIGO,
            datainicial: formatarDataFb(filtros.DATAINICIAL),
            datafinal: formatarDataFb(filtros.DATAFINAL),
            FOR_STATUS: filtros.FOR_STATUS,
            FOR_ATIVIDADE: desabilitar('atividade') ? '' : filtros.FOR_ATIVIDADE,
            ATI_DESCRICAO: desabilitar('atividade') ? '' : filtros.ATI_DESCRICAO,
        });
    }

    return <>
        <PettModal show={showModal} title="Relatórios de Fornecedores" fechar={false} size="md">
            <div className="row g-1">
                <PettFieldDrop size="col-12" label="RELATÓRIO" name="CODIGO" value={filtros.CODIGO} set={setFiltros} options={relatorios}/>
                <PettFieldDate size="col-6" label="CADASTRO INICIAL" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros}/>
                <PettFieldDate size="col-6" label="CADASTRO FINAL" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros}/>
                <PettFieldDrop size="col-12" label="STATUS" name="FOR_STATUS" value={filtros.FOR_STATUS} set={setFiltros} options={selectStatus}/>

                <PettFieldLoc size="col-3" label="ATIVIDADE" name="FOR_ATIVIDADE" value={filtros.FOR_ATIVIDADE} set={setFiltros} keyfilter="int" onClick={() => setShowAtividadesLoc(true)} onBlur={(e) => localizar(ATIVIDADES, e.target.value, setFiltros, mapaAtividades)} disabled={desabilitar('atividade')}/>
                <PettFieldText size="col-9" label="DESCRIÇÃO ATIVIDADE" name="ATI_DESCRICAO" value={filtros.ATI_DESCRICAO} readOnly disabled/>
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gerar" icone="checkmark" click={gerar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <AtividadesLoc showModal={showAtividadesLoc} onCloseModal={(data) => { selecionar(data, setFiltros, mapaAtividades); setShowAtividadesLoc(false); }}/>
    </>
}

export default FornecedoresRel;
