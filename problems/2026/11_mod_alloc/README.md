## Задание

1. Разработать модуль ядра Linux, выделяющий заданный объем памяти с помощью kmalloc и vmalloc по команде, получаемой из user-space через символьное устройство
2. Используя модуль, выяснить, какой максимальный объем можно выделить через kmalloc/vmalloc

## Сборка и запуск

```sh
make -C module
make -C userspace
sudo insmod module/mod_alloc.ko
sudo ./userspace/mod_alloc max kmalloc <max val>
sudo ./userspace/mod_alloc max vmalloc <max val>
sudo rmmod mod_alloc
```

## Результаты

kmalloc: 4194304 B = 4 MB
vmalloc: 26843545600 B = 25 GB. Фактически можно больше, но на моей системе с 32 GB приходит oom killer)

