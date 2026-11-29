//Atualizacoes:
//2026.11.29 - Criado: relatorios do TeleVendasRel do Firenet (rel01..rel06 do Phill).
import { useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { useLocalizar, VENDEDORES, VIAS } from '../../Hooks/useLocalizar';
import { useRelatorio } from '../../Hooks/useRelatorio';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import ViasLoc from '../../Componentes/Localizadores/ViasLoc';
import { formatarDataFb, primeiroDiaMes, ultimoDiaMes } from '../../Funcoes';

const mapaVendedores = { VEN_CODIGO: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };
const mapaVias       = { VIA_CODIGO: 'VIA_CODIGO', VIA_DESCRICAO: 'VIA_DESCRICAO' };

// mesma ordem do TeleVendasRel do Firenet. campos: os filtros habilitados em cada relatorio (ComboBox1Change).
const relatorios = [
    { value: 'rel01', label: 'Clientes sem agendamento',                campos: ['periodo', 'vendedor'] },
    { value: 'rel02', label: 'Clientes nunca agendados',                campos: ['vendedor'] },
    { value: 'rel03', label: 'Atendimentos por vendedor',               campos: ['periodo', 'data', 'status', 'vendedor', 'via'] },
    { value: 'rel04', label: 'Atendimentos por vendedor e temperatura', campos: ['periodo', 'data', 'status', 'temperatura', 'vendedor', 'via'] },
    { value: 'rel05', label: 'Atendimentos por via de contato',         campos: ['periodo', 'data', 'status', 'vendedor', 'via'] },
    { value: 'rel06', label: 'Estatísticas por período',                campos: ['periodo'] },
];

const selectData = [
    { value: 'ATENDIMENTO',     label: 'ATENDIMENTO' },
    { value: 'BAIXA',           label: 'BAIXA' },
    { value: 'CADASTRO',        label: 'CADASTRO' },
    { value: 'DEMONSTRACAO',    label: 'DEMONSTRAÇÃO' },
    { value: 'PROXIMO CONTATO', label: 'PRÓXIMO CONTATO' },
];

const selectStatus = [
    { value: 'TODOS',    label: 'TODOS' },
    { value: 'ABERTOS',  label: 'ABERTOS' },
    { value: 'BAIXADOS', label: 'BAIXADOS' },
];

const selectTemperatura = [
    { value: 'TODAS',             label: 'TODAS' },
    { value: '01 - SUPER QUENTE', label: '01 - SUPER QUENTE' },
    { value: '02 - QUENTE',       label: '02 - QUENTE' },
    { value: '03 - MORNO',        label: '03 - MORNO' },
    { value: '04 - FRIO',         label: '04 - FRIO' },
    { value: '05 - SUPER FRIO',   label: '05 - SUPER FRIO' },
];

function TelevendasRel(props) {
    const { showModal, onCloseModal } = props;
    const { localizar, selecionar } = useLocalizar();
    const { imprimir } = useRelatorio('firenet/televendas', 'TelevendasRel imprimir');
    const [ showLoc, setShowLoc ] = useState('');
    const [ filtros, setFiltros ] = useState({
        CODIGO: 'rel01',
        DATAINICIAL: formatarDataFb(primeiroDiaMes()),
        DATAFINAL: formatarDataFb(ultimoDiaMes()),
        DATA: 'ATENDIMENTO',
        STATUS: 'TODOS',
        TEMPERATURA: 'TODAS',
        VEN_CODIGO: '', VEN_NOME: '',
        VIA_CODIGO: '', VIA_DESCRICAO: '',
    });

    const campos = (relatorios.find(item => item.value === filtros.CODIGO) || relatorios[0]).campos;
    const desabilitar = (nome) => !campos.includes(nome);
    // no Firenet, "clientes sem agendamento" usa sempre a data do proximo contato.
    const data = filtros.CODIGO === 'rel01' ? 'PROXIMO CONTATO' : filtros.DATA;

    function gerar() {
        // op = rel01..rel06 (o useRelatorio manda op=relatorio, e o campo op daqui substitui).
        imprimir({
            op: filtros.CODIGO,
            datainicial: formatarDataFb(filtros.DATAINICIAL),
            datafinal: formatarDataFb(filtros.DATAFINAL),
            DATA: data,
            STATUS: filtros.STATUS,
            TEMPERATURA: desabilitar('temperatura') ? 'TODAS' : filtros.TEMPERATURA,
            VEN_CODIGO: desabilitar('vendedor') ? '' : filtros.VEN_CODIGO,
            VEN_NOME: desabilitar('vendedor') ? '' : filtros.VEN_NOME,
            VIA_CODIGO: desabilitar('via') ? '' : filtros.VIA_CODIGO,
            VIA_DESCRICAO: desabilitar('via') ? '' : filtros.VIA_DESCRICAO,
        });
    }

    function fecharLoc(data, mapa) {
        selecionar(data, setFiltros, mapa);
        setShowLoc('');
    }

    return <>
        <PettModal show={showModal} title="Relatórios de Televendas" fechar={false} size="md">
            <div className="row g-1">
                <PettFieldDrop size="col-12" label="RELATÓRIO" name="CODIGO" value={filtros.CODIGO} set={setFiltros} options={relatorios}/>
                <PettFieldDate size="col-6" label="DATA INICIAL" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros} disabled={desabilitar('periodo')}/>
                <PettFieldDate size="col-6" label="DATA FINAL" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros} disabled={desabilitar('periodo')}/>

                <PettFieldDrop size="col-6" label="DATA" name="DATA" value={data} set={setFiltros} options={selectData} disabled={desabilitar('data')}/>
                <PettFieldDrop size="col-6" label="STATUS" name="STATUS" value={filtros.STATUS} set={setFiltros} options={selectStatus} disabled={desabilitar('status')}/>
                <PettFieldDrop size="col-6" label="TEMPERATURA" name="TEMPERATURA" value={filtros.TEMPERATURA} set={setFiltros} options={selectTemperatura} disabled={desabilitar('temperatura')}/>
                <div className="col-6"></div>

                <PettFieldLoc size="col-3" label="TELEVENDA" name="VEN_CODIGO" value={filtros.VEN_CODIGO} set={setFiltros} keyfilter="int" onClick={() => setShowLoc('vendedor')} onBlur={(e) => localizar(VENDEDORES, e.target.value, setFiltros, mapaVendedores)} disabled={desabilitar('vendedor')}/>
                <PettFieldText size="col-9" label="NOME TELEVENDA" name="VEN_NOME" value={filtros.VEN_NOME} readOnly disabled/>

                <PettFieldLoc size="col-3" label="VIA" name="VIA_CODIGO" value={filtros.VIA_CODIGO} set={setFiltros} keyfilter="int" onClick={() => setShowLoc('via')} onBlur={(e) => localizar(VIAS, e.target.value, setFiltros, mapaVias)} disabled={desabilitar('via')}/>
                <PettFieldText size="col-9" label="DESCRIÇÃO VIA" name="VIA_DESCRICAO" value={filtros.VIA_DESCRICAO} readOnly disabled/>
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gerar" icone="checkmark" click={gerar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <VendedoresLoc showModal={showLoc==='vendedor'} onCloseModal={(data) => fecharLoc(data, mapaVendedores)}/>
        <ViasLoc       showModal={showLoc==='via'}      onCloseModal={(data) => fecharLoc(data, mapaVias)}/>
    </>
}

export default TelevendasRel;
