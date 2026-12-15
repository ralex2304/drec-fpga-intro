#include <linux/fs.h>
#include <linux/kstrtox.h>
#include <linux/miscdevice.h>
#include <linux/module.h>
#include <linux/slab.h>
#include <linux/string.h>
#include <linux/uaccess.h>
#include <linux/vmalloc.h>

static ssize_t alloc_write(struct file *file, const char __user *buf, size_t count, loff_t *pos)
{
	char command[32];
	unsigned long size;
	void *ptr;

	if (count < 3 || count >= sizeof(command))
		return -EINVAL;
	if (copy_from_user(command, buf, count))
		return -EFAULT;
	if (command[1] != ' ' || memchr(command, '\0', count))
		return -EINVAL;
	command[count] = '\0';
	if (kstrtoul(command + 2, 10, &size) || !size)
		return -EINVAL;

	switch (command[0]) {
        case 'k':
            if (size > KMALLOC_MAX_SIZE)
                return -ENOMEM;
            ptr = kmalloc(size, GFP_KERNEL);
            break;
        case 'v':
            ptr = vmalloc(size);
            break;
        default:
            return -EINVAL;
	}

	if (!ptr)
		return -ENOMEM;
	kvfree(ptr);
	return count;
}

static const struct file_operations alloc_fops = {
	.owner = THIS_MODULE,
	.write = alloc_write,
};

static struct miscdevice alloc_device = {
	.minor = MISC_DYNAMIC_MINOR,
	.name = "mod_alloc",
	.fops = &alloc_fops,
	.mode = 0200,
};

module_misc_device(alloc_device);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("kmalloc and vmalloc allocation probe");
