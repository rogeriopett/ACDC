//Atualizacoes:
//2026.12.16 - Criado: relatorios de CT-e do Firenet (ConhecimentosRel, 6 relatorios rel01..rel06 de firenet/ctes).
import { useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { useLocalizar, CLIENTES } from '../../Hooks/useLocalizar';
import { useRelatorio } from '../../Hooks/useRelatorio';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import { formatarDataFb, primeiroDiaMes, ultimoDiaMes } from '../../Funcoes';

const mapaRemetentes    = { CTE_REMETENTE: 'CLI_CODIGO', REMNOME: 'CLI_NOME' };
const mapaDestinatarios = { CTE_DESTINATARIO: 'CLI_CODIGO', DESNOME: 'CLI_NOME' };

// mesma ordem do ConhecimentosRel do Firenet. Todos exigem o periodo; remetente e destinatario so filtram o 01 e o 02, e o status nao
// vale para as inutilizacoes (05) e a verificacao de numeracao (06).
const relatorios = [
    { value: 'rel01', label: '01 - CT-e por destinatário',          status: true,  participantes: true },
    { value: 'rel02', label: '02 - CT-e por remetente',             status: true,  participantes: true },
    { value: 'rel03', label: '03 - CT-e por status',                status: true,  participantes: false },
    { value: 'rel04', label: '04 - CT-e por status com ICMS',       status: true,  participantes: false },
    { value: 'rel05', label: '05 - Inutilizações no período',       status: false, participantes: false },
    { value: 'rel06', label: '06 - Verificação de numeração',       status: false, participantes: false },
];

const selectStatus = [
    { value: 'TODOS', label: 'TODOS' },
    { value: 'ABERTOS', label: 'ABERTOS' },
    { value: 'FINALIZADOS', label: 'FINALIZADOS' },
    { value: 'CANCELADOS', label: 'CANCELADOS' },
    { value: 'INUTILIZADOS', label: 'INUTILIZADOS' },
];

function CtesRel(props) {
    const { showModal, onCloseModal } = props;
    const { localizar, selecionar } = useLocalizar();
    const { imprimir } = useRelatorio('firenet/ctes', 'CtesRel imprimir');
    const [ showLoc, setShowLoc ] = useState('');
    const [ filtros, setFiltros ] = useState({
        CODIGO: 'rel01',
        DATAINICIAL: formatarDataFb(primeiroDiaMes()),
        DATAFINAL: formatarDataFb(ultimoDiaMes()),
        STATUS: 'TODOS',
        CTE_REMETENTE: '', REMNOME: '',
        CTE_DESTINATARIO: '', DESNOME: '',
    });

    const relatorio = relatorios.find(item => item.value === filtros.CODIGO) || relatorios[0];

    function gerar() {
        // op = rel01..rel06 (o useRelatorio manda op=relatorio, e o campo op daqui substitui).
        imprimir({
            op: filtros.CODIGO,
            DATAINICIAL: formatarDataFb(filtros.DATAINICIAL),
            DATAFINAL: formatarDataFb(filtros.DATAFINAL),
            STATUS: relatorio.status ? filtros.STATUS : 'TODOS',
            CTE_REMETENTE: relatorio.participantes ? filtros.CTE_REMETENTE : '',
            CTE_DESTINATARIO: relatorio.participantes ? filtros.CTE_DESTINATARIO : '',
        });
    }

    function fecharLoc(data, mapa) {
        selecionar(data, setFiltros, mapa);
        setShowLoc('');
    }

    return <>
        <PettModal show={showModal} title="Relatórios de CT-e" fechar={false} size="md">
            <div className="row g-1">
                <PettFieldDrop size="col-12" label="RELATÓRIO" name="CODIGO" value={filtros.CODIGO} set={setFiltros} options={relatorios}/>
                <PettFieldDate size="col-6" label="EMISSÃO INICIAL" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros}/>
                <PettFieldDate size="col-6" label="EMISSÃO FINAL" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros}/>
                <PettFieldDrop size="col-12" label="STATUS" name="STATUS" value={filtros.STATUS} set={setFiltros} options={selectStatus} disabled={!relatorio.status}/>

                <PettFieldLoc size="col-3" label="REMETENTE" name="CTE_REMETENTE" value={filtros.CTE_REMETENTE} set={setFiltros} keyfilter="int" onClick={() => setShowLoc('remetente')} onBlur={(e) => localizar(CLIENTES, e.target.value, setFiltros, mapaRemetentes)} disabled={!relatorio.participantes}/>
                <PettFieldText size="col-9" label="NOME REMETENTE" name="REMNOME" value={filtros.REMNOME} readOnly disabled/>

                <PettFieldLoc size="col-3" label="DESTINATÁRIO" name="CTE_DESTINATARIO" value={filtros.CTE_DESTINATARIO} set={setFiltros} keyfilter="int" onClick={() => setShowLoc('destinatario')} onBlur={(e) => localizar(CLIENTES, e.target.value, setFiltros, mapaDestinatarios)} disabled={!relatorio.participantes}/>
                <PettFieldText size="col-9" label="NOME DESTINATÁRIO" name="DESNOME" value={filtros.DESNOME} readOnly disabled/>
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gerar" icone="checkmark" click={gerar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <ClientesLoc showModal={showLoc==='remetente'}    onCloseModal={(data) => fecharLoc(data, mapaRemetentes)}/>
        <ClientesLoc showModal={showLoc==='destinatario'} onCloseModal={(data) => fecharLoc(data, mapaDestinatarios)}/>
    </>
}

export default CtesRel;
