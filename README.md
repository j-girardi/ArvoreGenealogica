# Árvore Genealógica

App Flutter para desenhar árvores genealógicas no celular. Funciona offline e guarda tudo no próprio aparelho.

## Rodar

```powershell
flutter pub get
flutter test
flutter run -d chrome        # conferência rápida no navegador
flutter run                  # emulador Android ou celular por USB (precisa do Android Studio)
flutter build apk --release  # APK para instalar no celular
```

## Estrutura

| Pasta | Conteúdo |
|---|---|
| `lib/models` | `Person` e `FamilyTree` (JSON) |
| `lib/data` | repositório no Hive (local) |
| `lib/state` | `FamilyStore`: árvores, pessoas e vínculos |
| `lib/layout` | algoritmo que posiciona os cartões e as linhas |
| `lib/widgets` | cartão da pessoa e o desenho da árvore |
| `lib/screens` | lista de árvores, árvore e formulário de pessoa |
| `lib/export` | exportar PNG e PDF |

Observações:
- No Flutter 3.47 em diante, os widgets Material vêm de `package:material_ui/material_ui.dart`, e não mais de `package:flutter/material.dart`.
- Mantenha o projeto num caminho curto. O Windows trava caminhos com mais de 260 caracteres, e a compilação falha.

## Atualizar o app no celular sem perder os dados

O Android só instala um APK por cima do app (mantendo as árvores) quando:

1. o pacote é o mesmo: `com.arvore.arvore_genealogica` (não mude o `applicationId`);
2. a chave de assinatura é a mesma: `android/keystore/arvore-release.keystore`, configurada em `android/key.properties`;
3. o `versionCode` (o número depois do `+` em `pubspec.yaml`) não é menor que o instalado.

Para gerar cada nova versão, use sempre:

```powershell
.\build_release.ps1
```

O script aumenta o `versionCode`, gera o APK e confere se ele foi assinado com a chave original.
Se a chave estiver errada, ele para e avisa para não instalar. Sem `key.properties`, o build de release nem roda.

**Guarde uma cópia de `android/keystore/arvore-release.keystore` e `android/key.properties` fora deste computador.**
Sem essa chave não há como atualizar o app instalado: só desinstalando, e desinstalar apaga os dados.

Os dados ficam no Hive, na box `trees`, uma árvore por registro em JSON. Mudanças no modelo precisam continuar
lendo o formato antigo. O teste `test/data_compat_test.dart` guarda um registro gravado pela versão 1.0.0+1 e
falha se uma versão nova deixar de abri-lo.

Como garantia extra, a tela inicial tem **Exportar backup** e **Importar backup**: um arquivo `.json` com todas as árvores e fotos.
