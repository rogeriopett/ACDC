//Atualizacoes:
//2026.12.01 - Criado: relatorios de mensalidades do Firenet (MensalidadesRel, rel01 e rel02 do Phill).
import { useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { useLocalizar, CLIENTES, CONTAS, RECEITAS } from '../../Hooks/useLocalizar';
import { useRelatorio } from '../../Hooks/useRelatorio';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import ContasLoc from '../../Componentes/Localizadores/ContasLoc';
import ReceitasLoc from '../../Componentes/Localizadores/ReceitasLoc';
import { selectPeriodoMensalidade } from '../../Combox';
import { formatarDataFb, primeiroDiaMes, ultimoDiaMes } from '../../Funcoes';

const mapaClientes = { MNS_CLIENTE: 'CLI_CODIGO', CLI_NOME: 'CLI_NOME' };
const mapaContas   = { MNS_CONTA: 'CON_CODIGO', CON_NOME: 'CON_NOME' };
const mapaReceitas = { MNS_RECEITA: 'REC_CODIGO', REC_DESCRICAO: 'REC_DESCRICAO' };

// mesma ordem do MensalidadesRel do Firenet (os dois usam os mesmos filtros).
const relatorios = [
    { value: 'rel01', label: '01 - Mensalidades por receita' },
    { value: 'rel02', label: '02 - Mensalidades por período' },
];

const selectStatus = [
    { value: 'TODAS', label: 'TODAS' },
    { value: 'ATIVAS', label: 'ATIVAS' },
    { value: 'INATIVAS', label: 'INATIVAS' },
];

const selectPeriodo = [{ value: 'TODOS', label: 'TODOS' }, ...selectPeriodoMensalidade];

function MensalidadesRel(props) {
    const { showModal, onCloseModal } = props;
    const { localizar, selecionar } = useLocalizar();
    const { imprimir } = useRelatorio('firenet/mensalidades', 'MensalidadesRel imprimir');
    const [ showClientesLoc, setShowClientesLoc ] = useState(false);
    const [ showContasLoc, setShowContasLoc ] = useState(false);
    const [ showReceitasLoc, setShowReceitasLoc ] = useState(false);
    const [ filtros, setFiltros ] = useState({
        CODIGO: 'rel01',
        DATAINICIAL: formatarDataFb(primeiroDiaMes()),
        DATAFINAL: formatarDataFb(ultimoDiaMes()),
        MNS_STATUS: 'TODAS',
        MNS_PERIODO: 'TODOS',
        MNS_CLIENTE: '',
        CLI_NOME: '',
        MNS_CONTA: '',
        CON_NOME: '',
        MNS_RECEITA: '',
        REC_DESCRICAO: '',
    });

    function gerar() {
        // op = rel01/rel02 (o useRelatorio manda op=relatorio, e o campo op daqui substitui).
        imprimir({
            op: filtros.CODIGO,
            datainicial: formatarDataFb(filtros.DATAINICIAL),
            datafinal: formatarDataFb(filtros.DATAFINAL),
            MNS_STATUS: filtros.MNS_STATUS,
            MNS_PERIODO: filtros.MNS_PERIODO,
            MNS_CLIENTE: filtros.MNS_CLIENTE,
            CLI_NOME: filtros.CLI_NOME,
            MNS_CONTA: filtros.MNS_CONTA,
            CON_NOME: filtros.CON_NOME,
            MNS_RECEITA: filtros.MNS_RECEITA,
            REC_DESCRICAO: filtros.REC_DESCRICAO,
        });
    }

    return <>
        <PettModal show={showModal} title="Relatórios de Mensalidades" fechar={false} size="md">
            <div className="row g-1">
                <PettFieldDrop size="col-12" label="RELATÓRIO" name="CODIGO" value={filtros.CODIGO} set={setFiltros} options={relatorios}/>
                {/* como no Firenet, o periodo e o da data de cadastro da mensalidade */}
                <PettFieldDate size="col-6" label="CADASTRO DE" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros}/>
                <PettFieldDate size="col-6" label="CADASTRO ATÉ" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros}/>
                <PettFieldDrop size="col-6" label="STATUS" name="MNS_STATUS" value={filtros.MNS_STATUS} set={setFiltros} options={selectStatus}/>
                <PettFieldDrop size="col-6" label="PERÍODO" name="MNS_PERIODO" value={filtros.MNS_PERIODO} set={setFiltros} options={selectPeriodo}/>

                <PettFieldLoc size="col-3" label="CLIENTE" name="MNS_CLIENTE" value={filtros.MNS_CLIENTE} set={setFiltros} keyfilter="int" onClick={() => setShowClientesLoc(true)} onBlur={(e) => localizar(CLIENTES, e.target.value, setFiltros, mapaClientes)}/>
                <PettFieldText size="col-9" label="NOME CLIENTE" name="CLI_NOME" value={filtros.CLI_NOME} readOnly disabled/>
                <PettFieldLoc size="col-3" label="CONTA" name="MNS_CONTA" value={filtros.MNS_CONTA} set={setFiltros} keyfilter="int" onClick={() => setShowContasLoc(true)} onBlur={(e) => localizar(CONTAS, e.target.value, setFiltros, mapaContas)}/>
                <PettFieldText size="col-9" label="NOME CONTA" name="CON_NOME" value={filtros.CON_NOME} readOnly disabled/>
                <PettFieldLoc size="col-3" label="RECEITA" name="MNS_RECEITA" value={filtros.MNS_RECEITA} set={setFiltros} keyfilter="int" onClick={() => setShowReceitasLoc(true)} onBlur={(e) => localizar(RECEITAS, e.target.value, setFiltros, mapaReceitas)}/>
                <PettFieldText size="col-9" label="DESCRIÇÃO RECEITA" name="REC_DESCRICAO" value={filtros.REC_DESCRICAO} readOnly disabled/>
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
        <ReceitasLoc showModal={showReceitasLoc} onCloseModal={(data) => { selecionar(data, setFiltros, mapaReceitas); setShowReceitasLoc(false); }}/>
    </>
}

export default MensalidadesRel;
