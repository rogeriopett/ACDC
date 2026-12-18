//Atualizacoes:
//2026.12.18 - Criado a partir do EquipamentosPlaca: estado e consulta da placa (op consultarplaca de firenet/equipamentos),
//             usados pelo modal EquipamentosPlaca e pela tela ConsultarPlaca.
import { useContext, useState } from 'react';

import Api from '../Api';
import { AuthContext } from '../Contextos/Auth';
import { tratarCatch } from '../Funcoes';

// mascara AAA9A99 do MaskEdit1 do Firenet: 3 letras, 1 numero, 1 letra (Mercosul) ou numero (placa antiga) e 2 numeros.
// O que nao cabe na posicao e descartado (hifen e espacos inclusive).
const posicoesPlaca = [/[A-Z]/, /[A-Z]/, /[A-Z]/, /[0-9]/, /[A-Z0-9]/, /[0-9]/, /[0-9]/];

export function mascaraPlaca(texto) {
    let placa = '';
    for (const c of (texto ?? '').toUpperCase()) {
        if (placa.length >= posicoesPlaca.length) break;
        if (posicoesPlaca[placa.length].test(c)) placa += c;
    }
    return placa;
}

// codigo: EQP_CODIGO do cadastro aberto (fica fora da lista de equipamentos com a mesma placa).
export function useConsultaPlaca(codigo) {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ placa, setPlaca ] = useState({ PLACA: '' });
    const [ veiculo, setVeiculo ] = useState(null);
    const [ consultando, setConsultando ] = useState(false);

    // volta ao inicio com a placa informada (abertura do modal).
    function iniciar(inicial) {
        setPlaca({ PLACA: mascaraPlaca(inicial) });
        setVeiculo(null);
    }

    async function consultar() {
        if (!placa.PLACA) return;
        setConsultando(true);
        setVeiculo(null);
        try {
            const formData = new FormData();
            formData.set('op', 'consultarplaca');
            formData.set('empresa', empresaSelecionada.value);
            formData.set('PLACA', placa.PLACA);
            formData.set('EQP_CODIGO', codigo ?? '');
            const response = await Api.post('firenet/equipamentos', formData);
            if (response.data.erro === 'S') throw response;
            setVeiculo(response.data.msg);
        } catch (error) {
            tratarCatch('Consultar placa', error, logout);
        }
        setConsultando(false);
    }

    return { placa, setPlaca, veiculo, consultando, consultar, iniciar };
}
