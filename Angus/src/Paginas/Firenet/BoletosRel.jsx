//Atualizacoes:
//2026.12.01 - Criado: relatorios de boletos do Firenet (BoletosRel, rel01 a rel04 do Phill).
import { useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { useLocalizar, CLIENTES, CONTAS } from '../../Hooks/useLocalizar';
import { useRelatorio } from '../../Hooks/useRelatorio';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import ContasLoc from '../../Componentes/Localizadores/ContasLoc';
import { formatarDataFb, primeiroDiaMes, ultimoDiaMes } from '../../Funcoes';

const mapaClientes = { BOL_CLIENTE: 'CLI_CODIGO', CLI_NOME: 'CLI_NOME' };
const mapaContas   = { BOL_CONTA: 'CON_CODIGO', CON_NOME: 'CON_NOME' };

// mesma ordem do BoletosRel do Firenet (os quatro usam os mesmos filtros).
const relatorios = [
    { value: 'rel01', label: '01 - Boletos por cliente' },
    { value: 'rel02', label: '02 - Boletos por cliente com itens' },
    { value: 'rel03', label: '03 - Boletos por conta' },
    { value: 'rel04', label: '04 - Boletos por conta com itens' },
];

const selectStatus = [
    { value: 'TODOS', label: 'TODOS' },
    { value: 'ABERTOS', label: 'ABERTOS' },
    { value: 'BAIXADOS', label: 'BAIXADOS' },
    { value: 'CANCELADOS', label: 'CANCELADOS' },
];

const selectTipoData = [
    { value: 'CADASTRO', label: 'CADASTRO' },
    { value: 'VENCIMENTO', label: 'VENCIMENTO' },
    { value: 'PAGAMENTO', label: 'PAGAMENTO' },
];

function BoletosRel(props) {
    const { showModal, onCloseModal } = props;
    const { localizar, selecionar } = useLocalizar();
    const { imprimir } = useRelatorio('firenet/boletos', 'BoletosRel imprimir');
    const [ showClientesLoc, setShowClientesLoc ] = useState(false);
    const [ showContasLoc, setShowContasLoc ] = useState(false);
    const [ filtros, setFiltros ] = useState({
        CODIGO: 'rel01',
        TIPODATA: 'VENCIMENTO',
        DATAINICIAL: formatarDataFb(primeiroDiaMes()),
        DATAFINAL: formatarDataFb(ultimoDiaMes()),
        STATUS: 'TODOS',
        BOL_CLIENTE: '',
        CLI_NOME: '',
        BOL_CONTA: '',
        CON_NOME: '',
    });

    function gerar() {
        // op = rel01..rel04 (o useRelatorio manda op=relatorio, e o campo op daqui substitui).
        imprimir({
            op: filtros.CODIGO,
            TIPODATA: filtros.TIPODATA,
            datainicial: formatarDataFb(filtros.DATAINICIAL),
            datafinal: formatarDataFb(filtros.DATAFINAL),
            STATUS: filtros.STATUS,
            BOL_CLIENTE: filtros.BOL_CLIENTE,
            CLI_NOME: filtros.CLI_NOME,
            BOL_CONTA: filtros.BOL_CONTA,
            CON_NOME: filtros.CON_NOME,
        });
    }

    return <>
        <PettModal show={showModal} title="Relatórios de Boletos" fechar={false} size="md" position='top'>
            <div className="row g-1 mb-1">
                <PettFieldDrop size="col-12" label="RELATÓRIO" name="CODIGO" value={filtros.CODIGO} set={setFiltros} options={relatorios}/>
                <PettFieldDrop size="col-4" label="DATA" name="TIPODATA" value={filtros.TIPODATA} set={setFiltros} options={selectTipoData}/>
                <PettFieldDate size="col-4" label="DE" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros}/>
                <PettFieldDate size="col-4" label="ATÉ" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros}/>
                <PettFieldDrop size="col-4" label="STATUS" name="STATUS" value={filtros.STATUS} set={setFiltros} options={selectStatus}/>
            </div>

            <div className="row g-1">
                <PettFieldLoc size="col-3" label="CLIENTE" name="BOL_CLIENTE" value={filtros.BOL_CLIENTE} set={setFiltros} keyfilter="int" onClick={() => setShowClientesLoc(true)} onBlur={(e) => localizar(CLIENTES, e.target.value, setFiltros, mapaClientes)}/>
                <PettFieldText size="col-9" label="NOME CLIENTE" name="CLI_NOME" value={filtros.CLI_NOME} readOnly disabled/>
                <PettFieldLoc size="col-3" label="CONTA" name="BOL_CONTA" value={filtros.BOL_CONTA} set={setFiltros} keyfilter="int" onClick={() => setShowContasLoc(true)} onBlur={(e) => localizar(CONTAS, e.target.value, setFiltros, mapaContas)}/>
                <PettFieldText size="col-9" label="NOME CONTA" name="CON_NOME" value={filtros.CON_NOME} readOnly disabled/>
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gerar" icone="checkmark" click={gerar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <ClientesLoc showModal={showClientesLoc} onCloseModal={(data) => { selecionar(data, setFiltros, mapaClientes); setShowClientesLoc(false); }}/>
        <ContasLoc showModal={showContasLoc} onCloseModal={(data) => { selecionar(data, setFiltros, mapaContas); setShowContasLoc(false); }}/>
    </>
}

export default BoletosRel;
