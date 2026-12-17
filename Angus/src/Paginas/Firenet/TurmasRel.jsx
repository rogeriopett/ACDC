//Atualizacoes:
//2026.12.15 - Criado: relatorios de turmas do Firenet (TurmasRel, rel01 a rel11 da rota firenet/turmas do Phill). Os filtros que o
//             relatorio escolhido nao usa ficam desabilitados.
import { useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { useLocalizar, VENDEDORES } from '../../Hooks/useLocalizar';
import { useRelatorio } from '../../Hooks/useRelatorio';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { selectStatusMatricula } from '../../Combox';
import { formatarDataFb, primeiroDiaMes, ultimoDiaMes } from '../../Funcoes';

const mapaVendedores = { TUR_PROFESSOR: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };

// mesma ordem do TurmasRel do Firenet; os filtros de cada um seguem o TurmasRelatorio do Phill.
const relatorios = [
    { value: 'rel01', label: '01 - Turmas por professor (data cadastro)',            filtros: ['PERIODO', 'PROFESSOR', 'STATUS'] },
    { value: 'rel02', label: '02 - Turmas por professor (data início)',              filtros: ['PERIODO', 'PROFESSOR', 'STATUS'] },
    { value: 'rel03', label: '03 - Turmas por professor e período (data cadastro)',   filtros: ['PERIODO', 'PROFESSOR', 'STATUS', 'TUR_PERIODO'] },
    { value: 'rel04', label: '04 - Turmas por professor e período (data início)',     filtros: ['PERIODO', 'PROFESSOR', 'STATUS', 'TUR_PERIODO'] },
    { value: 'rel05', label: '05 - Ficha de chamada',                                filtros: ['PERIODO', 'PROFESSOR', 'STATUS', 'TUR_PERIODO', 'TURMA', 'DATACHAMADA'] },
    { value: 'rel06', label: '06 - Ficha de chamada preenchida',                      filtros: ['PERIODO', 'PROFESSOR', 'STATUS', 'TUR_PERIODO', 'TURMA', 'DATACHAMADA'] },
    { value: 'rel07', label: '07 - Frequência dos alunos',                            filtros: ['PERIODO', 'STATUS', 'TUR_PERIODO', 'TURMA'] },
    { value: 'rel08', label: '08 - Conteúdos das aulas',                              filtros: ['PERIODO', 'STATUS', 'TUR_PERIODO', 'TURMA'] },
    { value: 'rel09', label: '09 - Turmas sem calendário',                            filtros: [] },
    { value: 'rel10', label: '10 - Planilha de notas',                                filtros: ['PERIODO', 'STATUS', 'TUR_PERIODO', 'TURMA', 'MAT_STATUS'] },
    { value: 'rel11', label: '11 - Planilha de notas preenchida',                     filtros: ['PERIODO', 'STATUS', 'TUR_PERIODO', 'TURMA', 'MAT_STATUS'] },
];

const selectStatus = [
    { value: 'TODAS', label: 'TODAS' },
    { value: 'ABERTAS', label: 'ABERTAS' },
    { value: 'BAIXADAS', label: 'BAIXADAS' },
];

const statusMatricula = [{ value: '', label: 'TODAS' }, ...selectStatusMatricula];

// props: showModal, turma (TUR_CODIGO da tela, ja vem no filtro), onCloseModal.
function TurmasRel(props) {
    const { showModal, onCloseModal } = props;
    const { localizar, selecionar } = useLocalizar();
    const { imprimir } = useRelatorio('firenet/turmas', 'TurmasRel imprimir');
    const [ showVendedoresLoc, setShowVendedoresLoc ] = useState(false);
    const [ filtros, setFiltros ] = useState({
        CODIGO: 'rel01',
        DATAINICIAL: formatarDataFb(primeiroDiaMes()),
        DATAFINAL: formatarDataFb(ultimoDiaMes()),
        TUR_STATUS: 'TODAS',
        TUR_PROFESSOR: '',
        VEN_NOME: '',
        TUR_PERIODO: '',
        TUR_CODIGO: props.turma ?? '',
        MAT_STATUS: '',
        DATACHAMADA: '',
    });

    const usados = relatorios.find((r) => r.value===filtros.CODIGO)?.filtros ?? [];
    const usa = (filtro) => usados.includes(filtro);

    function gerar() {
        // op = relNN (o useRelatorio manda op=relatorio, e o campo op daqui substitui). Filtro que o relatorio nao usa vai vazio.
        imprimir({
            op: filtros.CODIGO,
            DATAINICIAL: usa('PERIODO') ? formatarDataFb(filtros.DATAINICIAL) : '',
            DATAFINAL: usa('PERIODO') ? formatarDataFb(filtros.DATAFINAL) : '',
            TUR_STATUS: usa('STATUS') ? filtros.TUR_STATUS : '',
            TUR_PROFESSOR: usa('PROFESSOR') ? filtros.TUR_PROFESSOR : '',
            VEN_NOME: usa('PROFESSOR') ? filtros.VEN_NOME : '',
            TUR_PERIODO: usa('TUR_PERIODO') ? filtros.TUR_PERIODO : '',
            TUR_CODIGO: usa('TURMA') ? filtros.TUR_CODIGO : '',
            MAT_STATUS: usa('MAT_STATUS') ? filtros.MAT_STATUS : '',
            DATACHAMADA: usa('DATACHAMADA') && filtros.DATACHAMADA ? formatarDataFb(filtros.DATACHAMADA) : '',
        });
    }

    return <>
        <PettModal show={showModal} title="Relatórios de Turmas" fechar={false} size="md">
            <div className="row g-1">
                <PettFieldDrop size="col-12" label="RELATÓRIO" name="CODIGO" value={filtros.CODIGO} set={setFiltros} options={relatorios}/>
                <PettFieldDate size="col-6" label="DATA INICIAL" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros} disabled={!usa('PERIODO')}/>
                <PettFieldDate size="col-6" label="DATA FINAL" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros} disabled={!usa('PERIODO')}/>

                <PettFieldLoc size="col-3" label="PROFESSOR" name="TUR_PROFESSOR" value={filtros.TUR_PROFESSOR} set={setFiltros} keyfilter="int" onClick={() => setShowVendedoresLoc(true)} onBlur={(e) => localizar(VENDEDORES, e.target.value, setFiltros, mapaVendedores)} readOnly={!usa('PROFESSOR')} disabled={!usa('PROFESSOR')}/>
                <PettFieldText size="col-9" label="NOME PROFESSOR" name="VEN_NOME" value={filtros.VEN_NOME} readOnly disabled/>

                <PettFieldDrop size="col-6" label="STATUS DA TURMA" name="TUR_STATUS" value={filtros.TUR_STATUS} set={setFiltros} options={selectStatus} disabled={!usa('STATUS')}/>
                <PettFieldText size="col-3" label="PERÍODO" name="TUR_PERIODO" value={filtros.TUR_PERIODO} set={setFiltros} keyfilter="int" readOnly={!usa('TUR_PERIODO')} disabled={!usa('TUR_PERIODO')}/>
                <PettFieldText size="col-3" label="TURMA" name="TUR_CODIGO" value={filtros.TUR_CODIGO} set={setFiltros} keyfilter="int" readOnly={!usa('TURMA')} disabled={!usa('TURMA')}/>

                <PettFieldDrop size="col-6" label="STATUS DA MATRÍCULA" name="MAT_STATUS" value={filtros.MAT_STATUS} set={setFiltros} options={statusMatricula} disabled={!usa('MAT_STATUS')}/>
                <PettFieldDate size="col-6" label="CHAMADA A PARTIR DE" name="DATACHAMADA" value={filtros.DATACHAMADA} set={setFiltros} disabled={!usa('DATACHAMADA')}/>
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gerar" icone="checkmark" click={gerar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <VendedoresLoc showModal={showVendedoresLoc} onCloseModal={(data) => { selecionar(data, setFiltros, mapaVendedores); setShowVendedoresLoc(false); }}/>
    </>
}

export default TurmasRel;
